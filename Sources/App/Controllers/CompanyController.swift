import Fluent
import Vapor

/// Moving companies: public listings, user submissions, claims by representatives and reviews.
struct CompanyController: RouteCollection {
    let submissionRateLimiter: RateLimiter

    func boot(routes: any RoutesBuilder) throws {
        let companies = routes.grouped("companies")
        // Optional auth on reads: owners/admins can see their own pending listing, and
        // signed-in users see which review is theirs.
        let optionalAuth = companies.grouped(UserBearerAuthenticator())
        optionalAuth.get(use: index)
        optionalAuth.get(":companyID", use: show)
        optionalAuth.get(":companyID", "reviews", use: reviews)

        let signedIn = companies.grouped(UserBearerAuthenticator(), User.guardMiddleware())
        signedIn.get("mine", use: mine)
        signedIn.put(":companyID", use: update)
        signedIn.put(":companyID", "reviews", "mine", use: upsertMyReview)
        signedIn.delete(":companyID", "reviews", "mine", use: deleteMyReview)

        // Writes that create moderation work are throttled separately.
        let throttled = signedIn.grouped(RateLimitMiddleware(limiter: submissionRateLimiter, scope: "submissions"))
        throttled.post(use: create)
        throttled.post(":companyID", "claims", use: claim)
        throttled.post(":companyID", "reviews", ":reviewID", "reports", use: reportReview)

        signedIn.grouped(RequireAdminMiddleware()).delete(":companyID", use: delete)
    }

    /// GET /companies?q=&city=&language=&verified=true&sort=rating|price|name&page=&per=
    ///
    /// Array-membership filters (service areas, languages) run in Swift: the approved catalogue
    /// is a few hundred rows, which keeps the SQL portable and simple.
    @Sendable
    func index(req: Request) async throws -> PageResponse<CompanyResponse> {
        var companies = try await Company.query(on: req.db)
            .filter(\.$status == .approved)
            .sort(\.$name)
            .all()

        if let term = req.query[String.self, at: "q"]?.trimmed.lowercased(), !term.isEmpty {
            companies = companies.filter {
                $0.name.lowercased().contains(term)
                    || $0.servicesOffered.contains { $0.lowercased().contains(term) }
            }
        }
        if let city = req.query[String.self, at: "city"]?.trimmed.lowercased(), !city.isEmpty {
            companies = companies.filter {
                $0.city?.lowercased() == city || $0.serviceAreas.contains { $0.lowercased() == city }
            }
        }
        if let language = req.query[String.self, at: "language"]?.trimmed.lowercased(), !language.isEmpty {
            companies = companies.filter { $0.languagesSpoken.contains { $0.lowercased() == language } }
        }
        if req.query[Bool.self, at: "verified"] == true {
            companies = companies.filter(\.isVerified)
        }

        switch req.query[String.self, at: "sort"] ?? "rating" {
        case "price":
            companies.sort { ($0.startingPrice ?? .infinity) < ($1.startingPrice ?? .infinity) }
        case "name":
            break // already sorted by name
        default:
            // Verified listings first, then by rating and number of reviews.
            companies.sort {
                ($0.isVerified ? 1 : 0, $0.averageRating ?? 0, $0.reviewCount)
                    > ($1.isVerified ? 1 : 0, $1.averageRating ?? 0, $1.reviewCount)
            }
        }

        let userID = req.auth.get(User.self)?.id
        return PageResponse(paginating: try companies.map { try CompanyResponse($0, currentUserID: userID) },
                            req.pageRequest(defaultPer: 12, maxPer: 50))
    }

    @Sendable
    func show(req: Request) async throws -> CompanyResponse {
        let company = try await findVisible(req)
        return try CompanyResponse(company, currentUserID: req.auth.get(User.self)?.id)
    }

    /// GET /companies/mine: listings the caller manages or submitted.
    @Sendable
    func mine(req: Request) async throws -> [CompanyResponse] {
        let userID = try req.auth.require(User.self).requireID()
        return try await Company.query(on: req.db)
            .group(.or) { group in
                group.filter(\.$owner.$id == userID)
                group.filter(\.$submittedBy.$id == userID)
            }
            .sort(\.$name)
            .all()
            .map { try CompanyResponse($0, currentUserID: userID) }
    }

    /// POST /companies: users suggest a company (pending moderation); admins publish directly.
    @Sendable
    func create(req: Request) async throws -> Response {
        let user = try req.auth.require(User.self)
        try CompanyInput.validate(content: req)
        let company = Company(name: "", status: user.isAdmin ? .approved : .pending,
                              source: user.isAdmin ? .admin : .submission)
        try req.content.decode(CompanyInput.self).apply(to: company)
        company.$submittedBy.id = try user.requireID()
        try await company.save(on: req.db)
        req.logger.info("Company submitted", metadata: ["companyID": .string(company.id?.uuidString ?? "?")])
        return try await CompanyResponse(company, currentUserID: user.id).encodeResponse(status: .created, for: req)
    }

    /// PUT /companies/:id: the verified owner or an administrator edits the listing.
    @Sendable
    func update(req: Request) async throws -> CompanyResponse {
        let user = try req.auth.require(User.self)
        let company = try await find(req)
        guard user.isAdmin || (company.$owner.id != nil && company.$owner.id == user.id) else {
            throw Abort(.forbidden, reason: "Only the verified owner of this listing can edit it. Claim it first.")
        }
        try CompanyInput.validate(content: req)
        // The KvK number of a verified listing was checked by a moderator during the claim;
        // only an administrator may change it afterwards.
        let verifiedKvK = company.verifiedAt != nil ? company.kvkNumber : nil
        try req.content.decode(CompanyInput.self).apply(to: company)
        if !user.isAdmin, let verifiedKvK {
            company.kvkNumber = verifiedKvK
        }
        try await company.save(on: req.db)
        return try CompanyResponse(company, currentUserID: user.id)
    }

    @Sendable
    func delete(req: Request) async throws -> HTTPStatus {
        try await find(req).delete(on: req.db)
        return .noContent
    }

    /// POST /companies/:id/claims: a representative asks to manage the listing.
    @Sendable
    func claim(req: Request) async throws -> Response {
        let user = try req.auth.require(User.self)
        let userID = try user.requireID()
        let company = try await findVisible(req)
        let companyID = try company.requireID()

        if company.$owner.id != nil {
            throw Abort(.conflict, reason: "This listing is already managed by a verified representative.")
        }
        try CompanyClaimInput.validate(content: req)
        let input = try req.content.decode(CompanyClaimInput.self)
        guard let kvk = try BusinessIdentifiers.kvkNumber(input.kvkNumber) else {
            throw Abort(.unprocessableEntity, reason: "kvkNumber is required.")
        }

        let claim = CompanyClaim(
            companyID: companyID,
            userID: userID,
            kvkNumber: kvk,
            jobTitle: try input.jobTitle.requiredText("jobTitle", maxLength: 100),
            message: try input.message.optionalText("message", maxLength: 1000)
        )
        do {
            try await claim.save(on: req.db)
        } catch let error as any DatabaseError where error.isConstraintFailure {
            throw Abort(.conflict, reason: "You have already submitted a claim for this company.")
        }
        claim.$company.value = company
        return try await CompanyClaimResponse(claim, includeClaimant: false).encodeResponse(status: .created, for: req)
    }

    // MARK: - Reviews

    /// GET /companies/:companyID/reviews?page=&per=
    @Sendable
    func reviews(req: Request) async throws -> PageResponse<ReviewResponse> {
        let company = try await findVisible(req)
        let currentUserID = req.auth.get(User.self)?.id
        return try await CompanyReview.query(on: req.db)
            .filter(\.$company.$id == company.requireID())
            .filter(\.$isHidden == false)
            .with(\.$user)
            .sort(\.$createdAt, .descending)
            .paginated(req.pageRequest(defaultPer: 10, maxPer: 50)) { try ReviewResponse($0, currentUserID: currentUserID) }
    }

    /// PUT /companies/:companyID/reviews/mine: creates or replaces the caller's review.
    @Sendable
    func upsertMyReview(req: Request) async throws -> ReviewResponse {
        let user = try req.auth.require(User.self)
        let userID = try user.requireID()
        let company = try await findVisible(req)
        let companyID = try company.requireID()

        // Review policy: no reviews of your own business (conflict of interest).
        if company.$owner.id == userID {
            throw Abort(.forbidden, reason: "You cannot review a company you represent.")
        }
        try ReviewInput.validate(content: req)
        let input = try req.content.decode(ReviewInput.self)
        let comment = try input.comment.optionalText("comment", maxLength: 1000)

        // "Verified move": the author completed a move with this company in the planner.
        let verifiedMove = try await Move.query(on: req.db)
            .filter(\.$user.$id == userID)
            .filter(\.$company.$id == companyID)
            .filter(\.$status == .completed)
            .count() > 0

        let review: CompanyReview
        do {
            review = try await req.db.transaction { db in
                let review = try await CompanyReview.query(on: db)
                    .filter(\.$company.$id == companyID)
                    .filter(\.$user.$id == userID)
                    .first()
                    ?? CompanyReview(companyID: companyID, userID: userID, rating: input.rating, comment: comment)
                review.rating = input.rating
                review.comment = comment
                review.isVerifiedMove = verifiedMove
                try await review.save(on: db)
                try await ReviewAggregator.refresh(companyID: companyID, on: db)
                return review
            }
        } catch let error as any DatabaseError where error.isConstraintFailure {
            throw Abort(.conflict, reason: "Your review is already being saved. Please retry.")
        }

        review.$user.value = user
        return try ReviewResponse(review, currentUserID: userID)
    }

    /// DELETE /companies/:companyID/reviews/mine
    @Sendable
    func deleteMyReview(req: Request) async throws -> HTTPStatus {
        let userID = try req.auth.require(User.self).requireID()
        let companyID = try await find(req).requireID()

        try await req.db.transaction { db in
            guard let review = try await CompanyReview.query(on: db)
                .filter(\.$company.$id == companyID)
                .filter(\.$user.$id == userID)
                .first()
            else {
                throw Abort(.notFound, reason: "You have not reviewed this company.")
            }
            try await review.delete(on: db)
            try await ReviewAggregator.refresh(companyID: companyID, on: db)
        }
        return .noContent
    }

    /// POST /companies/:companyID/reviews/:reviewID/reports: notice-and-action for reviews.
    @Sendable
    func reportReview(req: Request) async throws -> HTTPStatus {
        let userID = try req.auth.require(User.self).requireID()
        let companyID = try await findVisible(req).requireID()
        let reviewID = try req.uuidParameter("reviewID")

        guard let review = try await CompanyReview.query(on: req.db)
            .filter(\.$id == reviewID)
            .filter(\.$company.$id == companyID)
            .filter(\.$isHidden == false)
            .first()
        else {
            throw Abort(.notFound, reason: "Review not found.")
        }
        if review.$user.id == userID {
            throw Abort(.unprocessableEntity, reason: "You cannot report your own review.")
        }
        try ReviewReportInput.validate(content: req)
        let input = try req.content.decode(ReviewReportInput.self)
        let report = ReviewReport(reviewID: reviewID, reporterID: userID, reason: input.reason,
                                  details: try input.details.optionalText("details", maxLength: 1000))
        do {
            try await report.save(on: req.db)
        } catch let error as any DatabaseError where error.isConstraintFailure {
            throw Abort(.conflict, reason: "You have already reported this review.")
        }
        return .created
    }

    // MARK: - Helpers

    private func find(_ req: Request) async throws -> Company {
        guard let company = try await Company.find(req.uuidParameter("companyID"), on: req.db) else {
            throw Abort(.notFound, reason: "Company not found.")
        }
        return company
    }

    /// Unapproved listings are invisible (404) to everyone except admins and the submitter/owner.
    private func findVisible(_ req: Request) async throws -> Company {
        let company = try await find(req)
        if company.status == .approved { return company }
        if let user = req.auth.get(User.self),
           user.isAdmin || (user.id != nil && (company.$submittedBy.id == user.id || company.$owner.id == user.id)) {
            return company
        }
        throw Abort(.notFound, reason: "Company not found.")
    }
}

/// Keeps `companies.average_rating` / `review_count` consistent with visible `company_reviews`.
/// Always called inside the same transaction as the review write.
enum ReviewAggregator {
    static func refresh(companyID: UUID, on db: any Database) async throws {
        guard let company = try await Company.find(companyID, on: db) else { return }
        let ratings = try await CompanyReview.query(on: db)
            .filter(\.$company.$id == companyID)
            .filter(\.$isHidden == false)
            .all(\.$rating)

        company.reviewCount = ratings.count
        company.averageRating = ratings.isEmpty
            ? nil
            : (Double(ratings.reduce(0, +)) / Double(ratings.count) * 100).rounded() / 100
        try await company.save(on: db)
    }
}
