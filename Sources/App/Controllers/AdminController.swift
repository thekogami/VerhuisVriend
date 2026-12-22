import Fluent
import Vapor

/// User administration. Mounted behind `RequireAdminMiddleware`.
struct AdminController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        let admin = routes.grouped("admin")
            .grouped(UserBearerAuthenticator(), User.guardMiddleware(), RequireAdminMiddleware())
        admin.get("users", use: listUsers)
        admin.patch("users", ":userID", use: updateUser)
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
