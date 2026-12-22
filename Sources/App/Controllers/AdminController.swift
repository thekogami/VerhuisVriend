import Fluent
import Vapor

/// User administration and content moderation. Mounted behind `RequireAdminMiddleware`.
struct AdminController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        let admin = routes.grouped("admin")
            .grouped(UserBearerAuthenticator(), User.guardMiddleware(), RequireAdminMiddleware())
        admin.get("users", use: listUsers)
        admin.patch("users", ":userID", use: updateUser)

        admin.get("companies", use: listCompanies)
        admin.patch("companies", ":companyID", use: updateCompanyStatus)
        admin.get("claims", use: listClaims)
        admin.patch("claims", ":claimID", use: decideClaim)
        admin.get("review-reports", use: listReports)
        admin.patch("review-reports", ":reportID", use: decideReport)
    }

    // MARK: - Companies

    /// GET /admin/companies?status=pending&page=&per=
    @Sendable
    func listCompanies(req: Request) async throws -> PageResponse<CompanyResponse> {
        let query = Company.query(on: req.db)
        if let raw = req.query[String.self, at: "status"] {
            guard let status = Company.Status(rawValue: raw) else {
                throw Abort(.badRequest, reason: "Unknown status '\(raw)'.")
            }
            query.filter(\.$status == status)
        }
        return try await query
            .sort(\.$createdAt, .descending)
            .sort(\.$id)
            .paginated(req.pageRequest()) { try CompanyResponse($0) }
    }

    /// PATCH /admin/companies/:companyID { status }: approve or reject a listing.
    @Sendable
    func updateCompanyStatus(req: Request) async throws -> CompanyResponse {
        guard let company = try await Company.find(req.uuidParameter("companyID"), on: req.db) else {
            throw Abort(.notFound, reason: "Company not found.")
        }
        company.status = try req.content.decode(AdminCompanyStatusInput.self).status
        try await company.save(on: req.db)
        audit(req, "Company status changed", ["companyID": company.id?.uuidString, "status": company.status.rawValue])
        return try CompanyResponse(company)
    }

    // MARK: - Claims

    /// GET /admin/claims?status=pending
    @Sendable
    func listClaims(req: Request) async throws -> PageResponse<CompanyClaimResponse> {
        let query = CompanyClaim.query(on: req.db).with(\.$company).with(\.$user)
        if let raw = req.query[String.self, at: "status"] {
            guard let status = CompanyClaim.Status(rawValue: raw) else {
                throw Abort(.badRequest, reason: "Unknown status '\(raw)'.")
            }
            query.filter(\.$status == status)
        }
        return try await query
            .sort(\.$createdAt, .ascending)
            .paginated(req.pageRequest()) { try CompanyClaimResponse($0, includeClaimant: true) }
    }

    /// PATCH /admin/claims/:claimID { status: approved|rejected }
    ///
    /// Approving makes the claimant the verified owner, publishes the listing and rejects any
    /// competing pending claims, all in one transaction.
    @Sendable
    func decideClaim(req: Request) async throws -> CompanyClaimResponse {
        let admin = try req.auth.require(User.self)
        let adminID = try admin.requireID()
        let claimID = try req.uuidParameter("claimID")
        let decision = try req.content.decode(AdminClaimDecisionInput.self).status
        guard decision != .pending else {
            throw Abort(.unprocessableEntity, reason: "A decision must be 'approved' or 'rejected'.")
        }

        let claim = try await req.db.transaction { db -> CompanyClaim in
            guard let claim = try await CompanyClaim.query(on: db)
                .filter(\.$id == claimID)
                .with(\.$company)
                .with(\.$user)
                .first()
            else {
                throw Abort(.notFound, reason: "Claim not found.")
            }
            guard claim.status == .pending else {
                throw Abort(.conflict, reason: "This claim has already been decided.")
            }
            claim.status = decision
            claim.$reviewedBy.id = adminID
            claim.reviewedAt = Date()
            try await claim.save(on: db)

            if decision == .approved {
                let company = claim.company
                if company.$owner.id != nil {
                    throw Abort(.conflict, reason: "This listing already has a verified owner.")
                }
                company.$owner.id = claim.$user.id
                company.verifiedAt = Date()
                company.kvkNumber = claim.kvkNumber
                if company.status == .pending { company.status = .approved }
                try await company.save(on: db)

                try await CompanyClaim.query(on: db)
                    .filter(\.$company.$id == company.requireID())
                    .filter(\.$status == .pending)
                    .set(\.$status, to: .rejected)
                    .set(\.$reviewedAt, to: Date())
                    .update()
            }
            return claim
        }
        audit(req, "Company claim decided", ["claimID": claimID.uuidString, "status": decision.rawValue])
        return try CompanyClaimResponse(claim, includeClaimant: true)
    }

    // MARK: - Review reports

    /// GET /admin/review-reports?status=open
    @Sendable
    func listReports(req: Request) async throws -> PageResponse<ReviewReportResponse> {
        let query = ReviewReport.query(on: req.db).with(\.$review)
        if let raw = req.query[String.self, at: "status"] {
            guard let status = ReviewReport.Status(rawValue: raw) else {
                throw Abort(.badRequest, reason: "Unknown status '\(raw)'.")
            }
            query.filter(\.$status == status)
        }
        return try await query
            .sort(\.$createdAt, .ascending)
            .paginated(req.pageRequest()) { try ReviewReportResponse($0) }
    }

    /// PATCH /admin/review-reports/:reportID { action: dismiss|hide_review }
    ///
    /// Hiding resolves every open report on the same review and recomputes the company rating.
    @Sendable
    func decideReport(req: Request) async throws -> ReviewReportResponse {
        let reportID = try req.uuidParameter("reportID")
        let action = try req.content.decode(AdminReportDecisionInput.self).action

        let report = try await req.db.transaction { db -> ReviewReport in
            guard let report = try await ReviewReport.query(on: db)
                .filter(\.$id == reportID)
                .with(\.$review)
                .first()
            else {
                throw Abort(.notFound, reason: "Report not found.")
            }
            let now = Date()
            switch action {
            case .dismiss:
                report.status = .dismissed
                report.resolvedAt = now
                try await report.save(on: db)
            case .hideReview:
                let review = report.review
                review.isHidden = true
                try await review.save(on: db)
                try await ReviewReport.query(on: db)
                    .filter(\.$review.$id == review.requireID())
                    .filter(\.$status == .open)
                    .set(\.$status, to: .actioned)
                    .set(\.$resolvedAt, to: now)
                    .update()
                try await ReviewAggregator.refresh(companyID: review.$company.id, on: db)
                report.status = .actioned
                report.resolvedAt = now
            }
            return report
        }
        audit(req, "Review report decided", ["reportID": reportID.uuidString, "action": action.rawValue])
        return try ReviewReportResponse(report)
    }

    private func audit(_ req: Request, _ message: Logger.Message, _ fields: [String: String?]) {
        var metadata: Logger.Metadata = ["adminID": .string(req.auth.get(User.self)?.id?.uuidString ?? "?")]
        for (key, value) in fields {
            metadata[key] = .string(value ?? "?")
        }
        req.logger.notice(message, metadata: metadata)
    }

    /// GET /admin/users?q=&page=&per=
    @Sendable
    func listUsers(req: Request) async throws -> PageResponse<AdminUserResponse> {
        let query = User.query(on: req.db)
        if let term = req.query[String.self, at: "q"]?.trimmed, !term.isEmpty {
            let pattern = likePattern(containing: String(term.prefix(100)))
            query.group(.or) { group in
                group.filter(\.$name, .custom("ILIKE"), pattern)
                group.filter(\.$email, .custom("ILIKE"), pattern)
            }
        }
        return try await query
            .sort(\.$createdAt, .descending)
            .paginated(req.pageRequest()) { try AdminUserResponse($0) }
    }

    /// PATCH /admin/users/:userID: change role or (de)activate an account.
    /// Deactivation revokes all sessions immediately.
    @Sendable
    func updateUser(req: Request) async throws -> AdminUserResponse {
        let admin = try req.auth.require(User.self)
        let targetID = try req.uuidParameter("userID")
        guard let user = try await User.find(targetID, on: req.db) else {
            throw Abort(.notFound, reason: "User not found.")
        }
        let input = try req.content.decode(AdminUpdateUserRequest.self)

        if try targetID == admin.requireID(), input.role == .user || input.isActive == false {
            throw Abort(.unprocessableEntity, reason: "Administrators cannot demote or deactivate themselves.")
        }

        if let role = input.role { user.role = role }
        if let isActive = input.isActive { user.isActive = isActive }

        try await req.db.transaction { db in
            try await user.save(on: db)
            if !user.isActive {
                try await UserToken.query(on: db).filter(\.$user.$id == targetID).delete()
            }
        }
        req.logger.info("Admin updated user", metadata: [
            "adminID": .string(admin.id?.uuidString ?? "?"),
            "userID": .string(targetID.uuidString),
        ])
        return try AdminUserResponse(user)
    }
}
