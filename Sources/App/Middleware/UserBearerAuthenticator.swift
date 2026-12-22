import Fluent
import Vapor

/// Resolves `Authorization: Bearer <token>` into the authenticated `User` (and its `UserToken`).
///
/// The incoming token is hashed and looked up by digest, expired sessions are purged on sight,
/// and deactivated accounts are rejected even if they still hold a valid token.
struct UserBearerAuthenticator: AsyncBearerAuthenticator {
    func authenticate(bearer: BearerAuthorization, for request: Request) async throws {
        // Cheap sanity check before touching the database.
        guard !bearer.token.isEmpty, bearer.token.count <= 128 else { return }

        guard let token = try await UserToken.query(on: request.db)
            .filter(\.$tokenHash == UserToken.hash(bearer.token))
            .with(\.$user)
            .first()
        else { return }

        if token.isExpired {
            try await token.delete(on: request.db)
            return
        }

        guard token.user.isActive else { return }

        request.auth.login(token.user)
        request.auth.login(token)
    }
}

/// Rejects authenticated users who are not administrators. Must run after `User.guardMiddleware()`.
struct RequireAdminMiddleware: AsyncMiddleware {
    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let user = try request.auth.require(User.self)
        guard user.isAdmin else {
            throw Abort(.forbidden, reason: "Administrator privileges are required.")
        }
        return try await next.respond(to: request)
    }
}
