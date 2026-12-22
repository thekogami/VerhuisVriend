import Fluent
import Vapor

/// Personal notes, optionally attached to one of the user's moves.
struct NoteController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        let notes = routes.grouped("notes").grouped(UserBearerAuthenticator(), User.guardMiddleware())
        notes.get(use: index)
        notes.post(use: create)
        notes.get(":noteID", use: show)
        notes.put(":noteID", use: update)
        notes.delete(":noteID", use: delete)
    }

    /// GET /notes?category=&moveID=&q=
    @Sendable
    func index(req: Request) async throws -> [NoteResponse] {
        let userID = try req.auth.require(User.self).requireID()
        let query = Note.query(on: req.db).filter(\.$user.$id == userID)

        if let raw = req.query[String.self, at: "category"] {
            guard let category = Note.Category(rawValue: raw) else {
                throw Abort(.badRequest, reason: "Unknown category '\(raw)'.")
            }
            query.filter(\.$category == category)
        }
        if let raw = req.query[String.self, at: "moveID"] {
            guard let moveID = UUID(uuidString: raw) else {
                throw Abort(.badRequest, reason: "Invalid moveID.")
            }
            query.filter(\.$move.$id == moveID)
        }
        if let term = req.query[String.self, at: "q"]?.trimmed, !term.isEmpty {
            let pattern = likePattern(containing: String(term.prefix(100)))
            query.group(.or) { group in
                group.filter(\.$title, .custom("ILIKE"), pattern)
                group.filter(\.$content, .custom("ILIKE"), pattern)
            }
        }

        return try await query
            .sort(\.$isPinned, .descending)
            .sort(\.$updatedAt, .descending)
            .limit(500)
            .all()
            .map { try NoteResponse($0) }
    }

    @Sendable
    func create(req: Request) async throws -> Response {
        let userID = try req.auth.require(User.self).requireID()
        let input = try await decode(req, userID: userID)

        let note = Note(
            userID: userID,
            moveID: input.moveID,
            title: try input.title.requiredText("title", maxLength: 200),
            content: try input.content.requiredText("content", maxLength: 10_000),
            category: input.category ?? .general,
            isPinned: input.isPinned ?? false
        )
        try await note.save(on: req.db)
        return try await NoteResponse(note).encodeResponse(status: .created, for: req)
    }

    @Sendable
    func show(req: Request) async throws -> NoteResponse {
        try await NoteResponse(findOwned(req))
    }

    @Sendable
    func update(req: Request) async throws -> NoteResponse {
        let note = try await findOwned(req)
        let input = try await decode(req, userID: note.$user.id)

        note.title = try input.title.requiredText("title", maxLength: 200)
        note.content = try input.content.requiredText("content", maxLength: 10_000)
        note.category = input.category ?? note.category
        note.isPinned = input.isPinned ?? note.isPinned
        note.$move.id = input.moveID
        try await note.save(on: req.db)
        return try NoteResponse(note)
    }

    @Sendable
    func delete(req: Request) async throws -> HTTPStatus {
        try await findOwned(req).delete(on: req.db)
        return .noContent
    }

    // MARK: - Helpers

    /// Decodes and validates the body, including that `moveID` belongs to the same user.
    private func decode(_ req: Request, userID: UUID) async throws -> NoteInput {
        try NoteInput.validate(content: req)
        let input = try req.content.decode(NoteInput.self)
        if let moveID = input.moveID {
            let owned = try await Move.query(on: req.db)
                .filter(\.$id == moveID)
                .filter(\.$user.$id == userID)
                .count() > 0
            guard owned else {
                throw Abort(.unprocessableEntity, reason: "moveID does not reference one of your moves.")
            }
        }
        return input
    }

    private func findOwned(_ req: Request) async throws -> Note {
        let userID = try req.auth.require(User.self).requireID()
        guard let note = try await Note.query(on: req.db)
            .filter(\.$id == req.uuidParameter("noteID"))
            .filter(\.$user.$id == userID)
            .first()
        else {
            throw Abort(.notFound, reason: "Note not found.")
        }
        return note
    }
}
