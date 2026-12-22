@testable import App
import Fluent
import Testing
import XCTVapor

/// Root of every test that touches the database. `.serialized` is inherited by the nested
/// suites declared in extensions, so they never race on the shared test database.
@Suite("API", .serialized)
struct APITests {}

/// Boots the app against the test database with a freshly migrated (and seeded) schema.
func withApp(_ test: (Application) async throws -> Void) async throws {
    let app = try await Application.make(.testing)
    do {
        try await configure(app)
        try await app.autoRevert()
        try await app.autoMigrate()
        try await test(app)
        try await app.autoRevert()
    } catch {
        try? await app.autoRevert()
        try await app.asyncShutdown()
        throw error
    }
    try await app.asyncShutdown()
}

let testPassword = "Password123"

struct RegisterBody: Content {
    var name = "Test User"
    var email: String
    var password = testPassword
}

struct LoginBody: Content {
    var email: String
    var password = testPassword
}

extension Application {
    /// Registers a new user through the API and returns the issued session.
    @discardableResult
    func registerUser(email: String = "user-\(UUID().uuidString.prefix(8))@example.com") async throws -> AuthResponse {
        let res = try await sendRequest(.POST, "api/v1/auth/register", beforeRequest: { req in
            try req.content.encode(RegisterBody(email: email))
        })
        #expect(res.status == .created)
        return try res.content.decode(AuthResponse.self)
    }

    /// Creates an administrator directly in the database and signs in through the API.
    func adminToken() async throws -> String {
        let email = "admin-\(UUID().uuidString.prefix(8))@example.com"
        try await User(name: "Admin", email: email, passwordHash: try Bcrypt.hash(testPassword), role: .admin).save(on: db)
        let res = try await sendRequest(.POST, "api/v1/auth/login", beforeRequest: { req in
            try req.content.encode(LoginBody(email: email))
        })
        #expect(res.status == .ok)
        return try res.content.decode(AuthResponse.self).token
    }

    /// Sends an authenticated request with an optional JSON body.
    func send<Body: Content>(
        _ method: HTTPMethod,
        _ path: String,
        token: String?,
        body: Body?
    ) async throws -> XCTHTTPResponse {
        try await sendRequest(method, path, beforeRequest: { req in
            if let token {
                req.headers.bearerAuthorization = BearerAuthorization(token: token)
            }
            if let body {
                try req.content.encode(body)
            }
        })
    }

    func send(_ method: HTTPMethod, _ path: String, token: String? = nil) async throws -> XCTHTTPResponse {
        try await send(method, path, token: token, body: Optional<EmptyBody>.none)
    }
}

struct EmptyBody: Content {}

/// A move date comfortably in the future, encoded without fractional seconds.
func futureMoveDate(daysFromNow days: Int = 60) -> Date {
    let date = Calendar.utc.date(byAdding: .day, value: days, to: Date())!
    return Date(timeIntervalSince1970: date.timeIntervalSince1970.rounded())
}
