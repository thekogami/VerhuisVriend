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
        me.grouped(RateLimitMiddleware(limiter: authRateLimiter, scope: "password"))
            .put("password", use: changePassword)
    }

    // POST /auth/register
    @Sendable
    func register(req: Request) async throws -> Response {
        try RegisterRequest.validate(content: req)
        let input = try req.content.decode(RegisterRequest.self)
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
