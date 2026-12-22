import Fluent
import Vapor

/// Registration, login/logout and self-service account management.
struct AuthController: RouteCollection {
    let authRateLimiter: RateLimiter

    func boot(routes: any RoutesBuilder) throws {
        let auth = routes.grouped("auth")

        // Credential endpoints get a much stricter, per-IP rate limit (brute-force protection).
        let limited = auth.grouped(RateLimitMiddleware(limiter: authRateLimiter, scope: "auth"))
        limited.post("register", use: register)
        limited.post("login", use: login)

        let protected = auth.grouped(UserBearerAuthenticator(), User.guardMiddleware())
        protected.post("logout", use: logout)
        protected.post("logout-all", use: logoutAll)

        let me = routes.grouped("users", "me").grouped(UserBearerAuthenticator(), User.guardMiddleware())
        me.get(use: currentUser)
        me.patch(use: updateProfile)
        me.delete(use: deleteAccount)
        me.grouped(RateLimitMiddleware(limiter: authRateLimiter, scope: "export"))
            .get("export", use: exportData)
        me.grouped(RateLimitMiddleware(limiter: authRateLimiter, scope: "password"))
            .put("password", use: changePassword)
    }

    // POST /auth/register
    @Sendable
    func register(req: Request) async throws -> Response {
        try RegisterRequest.validate(content: req)
        let input = try req.content.decode(RegisterRequest.self)
        guard input.acceptTerms else {
            throw Abort(.unprocessableEntity, reason: "You must accept the Terms of Service and Privacy Policy.")
        }
        try PasswordPolicy.validate(input.password)

        let email = User.normalize(email: input.email)
        if try await User.query(on: req.db).filter(\.$email == email).first() != nil {
            throw Abort(.conflict, reason: "An account with this email already exists.")
        }

        let user = User(
            name: try input.name.requiredText("name", maxLength: 100),
            email: email,
            passwordHash: try await PasswordHashing.hash(input.password, on: req),
            phone: try input.phone.optionalText("phone", maxLength: 32),
            preferredLocale: input.preferredLocale
        )
        user.lastLoginAt = Date()
        user.termsVersion = req.appConfig.termsVersion
        user.termsAcceptedAt = Date()

        do {
            try await user.save(on: req.db)
        } catch let error as any DatabaseError where error.isConstraintFailure {
            // Lost a race with a concurrent registration for the same address.
            throw Abort(.conflict, reason: "An account with this email already exists.")
        }

        let body = try await issueSession(for: user, on: req)
        req.logger.info("User registered", metadata: ["userID": .string(user.id?.uuidString ?? "?")])
        return try await body.encodeResponse(status: .created, for: req)
    }

    // POST /auth/login
    @Sendable
    func login(req: Request) async throws -> AuthResponse {
        try LoginRequest.validate(content: req)
        let input = try req.content.decode(LoginRequest.self)
        let invalid = Abort(.unauthorized, reason: "Invalid email or password.")

        guard let user = try await User.query(on: req.db)
            .filter(\.$email == User.normalize(email: input.email))
            .first()
        else {
            await PasswordHashing.simulateVerification(on: req)
            throw invalid
        }

        guard try await PasswordHashing.verify(input.password, hash: user.passwordHash, on: req) else {
            req.logger.notice("Failed login attempt", metadata: ["userID": .string(user.id?.uuidString ?? "?")])
            throw invalid
        }

        guard user.isActive else {
            throw Abort(.forbidden, reason: "This account has been deactivated.")
        }

        user.lastLoginAt = Date()
        try await user.save(on: req.db)
        return try await issueSession(for: user, on: req)
    }

    // POST /auth/logout: revokes only the session that made the request.
    @Sendable
    func logout(req: Request) async throws -> HTTPStatus {
        if let token = req.auth.get(UserToken.self) {
            try await token.delete(on: req.db)
        }
        req.auth.logout(UserToken.self)
        req.auth.logout(User.self)
        return .noContent
    }

    // POST /auth/logout-all: revokes every session of the user ("sign out everywhere").
    @Sendable
    func logoutAll(req: Request) async throws -> HTTPStatus {
        let user = try req.auth.require(User.self)
        try await UserToken.query(on: req.db).filter(\.$user.$id == user.requireID()).delete()
        return .noContent
    }

    // GET /users/me
    @Sendable
    func currentUser(req: Request) async throws -> UserResponse {
        try UserResponse(req.auth.require(User.self))
    }

    // PATCH /users/me
    @Sendable
    func updateProfile(req: Request) async throws -> UserResponse {
        let user = try req.auth.require(User.self)
        try UpdateProfileRequest.validate(content: req)
        let input = try req.content.decode(UpdateProfileRequest.self)

        if let name = input.name {
            user.name = try name.requiredText("name", maxLength: 100)
        }
        if input.phone != nil {
            user.phone = try input.phone.optionalText("phone", maxLength: 32)
        }
        if let locale = input.preferredLocale {
            user.preferredLocale = locale
        }
        try await user.save(on: req.db)
        return try UserResponse(user)
    }

    // PUT /users/me/password: re-authenticates, then revokes all *other* sessions.
    @Sendable
    func changePassword(req: Request) async throws -> HTTPStatus {
        let user = try req.auth.require(User.self)
        let input = try req.content.decode(ChangePasswordRequest.self)

        guard try await PasswordHashing.verify(input.currentPassword, hash: user.passwordHash, on: req) else {
            throw Abort(.unauthorized, reason: "Current password is incorrect.")
        }
        guard input.currentPassword != input.newPassword else {
            throw Abort(.unprocessableEntity, reason: "The new password must be different from the current one.")
        }
        try PasswordPolicy.validate(input.newPassword)

        user.passwordHash = try await PasswordHashing.hash(input.newPassword, on: req)
        let userID = try user.requireID()
        let currentTokenID = req.auth.get(UserToken.self)?.id

        try await req.db.transaction { db in
            try await user.save(on: db)
            var others = UserToken.query(on: db).filter(\.$user.$id == userID)
            if let currentTokenID {
                others = others.filter(\.$id != currentTokenID)
            }
            try await others.delete()
        }
        req.logger.info("Password changed", metadata: ["userID": .string(user.id?.uuidString ?? "?")])
        return .noContent
    }

    // DELETE /users/me: GDPR-style self-service deletion. Cascades to all owned data.
    @Sendable
    func deleteAccount(req: Request) async throws -> HTTPStatus {
        let user = try req.auth.require(User.self)
        let input = try req.content.decode(DeleteAccountRequest.self)

        guard try await PasswordHashing.verify(input.password, hash: user.passwordHash, on: req) else {
            throw Abort(.unauthorized, reason: "Password is incorrect.")
        }

        let reviewedCompanyIDs = try await CompanyReview.query(on: req.db)
            .filter(\.$user.$id == user.requireID())
            .all(\.$company.$id)

        try await req.db.transaction { db in
            try await user.delete(on: db)
            // Reviews were removed by the cascade; keep the denormalised ratings correct.
            for companyID in Set(reviewedCompanyIDs) {
                try await ReviewAggregator.refresh(companyID: companyID, on: db)
            }
        }
        req.logger.info("Account deleted", metadata: ["userID": .string(user.id?.uuidString ?? "?")])
        return .noContent
    }

    // GET /users/me/export: machine-readable copy of all personal data (GDPR Art. 15 & 20).
    @Sendable
    func exportData(req: Request) async throws -> Response {
        let user = try req.auth.require(User.self)
        let userID = try user.requireID()
        let db = req.db

        let moves = try await Move.query(on: db).filter(\.$user.$id == userID).sort(\.$moveDate).all()
        let moveIDs = moves.compactMap(\.id)
        var tasks: [MoveTask] = []
        if !moveIDs.isEmpty {
            tasks = try await MoveTask.query(on: db).filter(\.$move.$id ~~ moveIDs).all()
        }
        let tasksByMove = Dictionary(grouping: tasks, by: { $0.$move.id })

        var moveExports: [MoveDetailResponse] = []
        for move in moves {
            let moveTasks = tasksByMove[try move.requireID()] ?? []
            moveExports.append(MoveDetailResponse(
                move: try MoveResponse(move, tasks: moveTasks),
                tasks: try moveTasks.map { try TaskResponse($0) },
                company: nil,
                neighborhood: nil
            ))
        }

        let tokens = try await UserToken.query(on: db).filter(\.$user.$id == userID).all()
        let sessions: [DataExportResponse.Session] = tokens.map {
            DataExportResponse.Session(createdAt: $0.createdAt, expiresAt: $0.expiresAt, userAgent: $0.userAgent)
        }

        let notes: [NoteResponse] = try await Note.query(on: db).filter(\.$user.$id == userID).all()
            .map { try NoteResponse($0) }

        let reviewModels = try await CompanyReview.query(on: db).filter(\.$user.$id == userID).all()
        let reviews: [DataExportResponse.Review] = reviewModels.map {
            DataExportResponse.Review(companyID: $0.$company.id, rating: $0.rating, comment: $0.comment,
                                      isVerifiedMove: $0.isVerifiedMove, isHidden: $0.isHidden, createdAt: $0.createdAt)
        }

        let claimModels = try await CompanyClaim.query(on: db).filter(\.$user.$id == userID).all()
        let claims: [DataExportResponse.Claim] = claimModels.map {
            DataExportResponse.Claim(companyID: $0.$company.id, kvkNumber: $0.kvkNumber, jobTitle: $0.jobTitle,
                                     message: $0.message, status: $0.status, createdAt: $0.createdAt)
        }

        let reportModels = try await ReviewReport.query(on: db).filter(\.$reporter.$id == userID).all()
        let reports: [DataExportResponse.Report] = reportModels.map {
            DataExportResponse.Report(reviewID: $0.$review.id, reason: $0.reason, details: $0.details,
                                      status: $0.status, createdAt: $0.createdAt)
        }

        let submitted: [UUID] = try await Company.query(on: db).filter(\.$submittedBy.$id == userID).all().compactMap(\.id)

        let profile = DataExportResponse.Profile(
            id: userID, name: user.name, email: user.email, phone: user.phone, role: user.role,
            preferredLocale: user.preferredLocale, termsVersion: user.termsVersion,
            termsAcceptedAt: user.termsAcceptedAt, lastLoginAt: user.lastLoginAt, createdAt: user.createdAt
        )
        let export = DataExportResponse(
            exportedAt: Date(), profile: profile, sessions: sessions, moves: moveExports, notes: notes,
            reviews: reviews, companyClaims: claims, reviewReports: reports, submittedCompanyIDs: submitted
        )

        let response = try await export.encodeResponse(for: req)
        let stamp = ISO8601DateFormatter().string(from: Date()).prefix(10)
        response.headers.replaceOrAdd(name: .contentDisposition,
                                      value: "attachment; filename=\"verhuisvriend-export-\(stamp).json\"")
        response.headers.replaceOrAdd(name: .cacheControl, value: "no-store")
        return response
    }

    // MARK: - Helpers

    /// Creates a new session token, enforcing the per-user session cap and purging expired tokens.
    private func issueSession(for user: User, on req: Request) async throws -> AuthResponse {
        let userID = try user.requireID()
        let config = req.appConfig

        try await UserToken.query(on: req.db)
            .filter(\.$user.$id == userID)
            .filter(\.$expiresAt <= Date())
            .delete()

        let active = try await UserToken.query(on: req.db)
            .filter(\.$user.$id == userID)
            .sort(\.$createdAt, .descending)
            .all()
        let surplus = active.dropFirst(max(config.maxSessionsPerUser - 1, 0)).compactMap(\.id)
        if !surplus.isEmpty {
            try await UserToken.query(on: req.db).filter(\.$id ~~ surplus).delete()
        }

        let (token, plaintext) = try UserToken.generate(
            for: user,
            lifetime: config.tokenLifetime,
            userAgent: req.headers.first(name: .userAgent)
        )
        try await token.save(on: req.db)

        return AuthResponse(user: try UserResponse(user), token: plaintext, expiresAt: token.expiresAt)
    }
}
