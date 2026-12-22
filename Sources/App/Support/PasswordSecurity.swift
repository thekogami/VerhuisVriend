import Vapor

enum PasswordPolicy {
    static let minLength = 8
    /// bcrypt silently ignores bytes past 72, so longer passwords would give a false sense of security.
    static let maxBytes = 72

    static func validate(_ password: String) throws {
        guard password.count >= minLength else {
            throw Abort(.unprocessableEntity, reason: "Password must be at least \(minLength) characters long.")
        }
        guard password.utf8.count <= maxBytes else {
            throw Abort(.unprocessableEntity, reason: "Password must be at most \(maxBytes) bytes long.")
        }
        guard password.contains(where: \.isLetter), password.contains(where: \.isNumber) else {
            throw Abort(.unprocessableEntity, reason: "Password must contain at least one letter and one number.")
        }
    }
}

/// Bcrypt is deliberately slow, so it runs on the thread pool instead of blocking an event loop.
enum PasswordHashing {
    static func hash(_ password: String, on request: Request) async throws -> String {
        try await request.application.threadPool.runIfActive(eventLoop: request.eventLoop) {
            try Bcrypt.hash(password)
        }.get()
    }

    static func verify(_ password: String, hash: String, on request: Request) async throws -> Bool {
        try await request.application.threadPool.runIfActive(eventLoop: request.eventLoop) {
            try Bcrypt.verify(password, created: hash)
        }.get()
    }

    /// Spends the same time as a real verification so response timing does not reveal
    /// whether an e-mail address is registered.
    static func simulateVerification(on request: Request) async {
        _ = try? await verify("not-the-password", hash: dummyHash, on: request)
    }

    /// A real bcrypt hash (same cost as `Bcrypt.hash`), computed once and lazily.
    private static let dummyHash: String = (try? Bcrypt.hash(UUID().uuidString)) ?? ""
}
