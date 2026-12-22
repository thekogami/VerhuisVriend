@testable import App
import Fluent
import Testing
import XCTVapor

extension APITests {
    @Suite("Auth & accounts")
    struct AuthTests {
        @Test("Health endpoint reports the database as reachable")
        func health() async throws {
            try await withApp { app in
                let res = try await app.send(.GET, "health")
                #expect(res.status == .ok)
                #expect(res.body.string.contains("\"database\":\"ok\""))
            }
        }

        @Test("Register returns a session; the token works for /users/me")
        func registerAndMe() async throws {
            try await withApp { app in
                let session = try await app.registerUser(email: "Jane@Example.com")
                #expect(session.user.email == "jane@example.com")
                #expect(session.user.role == .user)
                #expect(session.expiresAt > Date())

                let me = try await app.send(.GET, "api/v1/users/me", token: session.token)
                #expect(me.status == .ok)
                #expect(try me.content.decode(UserResponse.self).id == session.user.id)
            }
        }

        @Test("Email uniqueness is case-insensitive")
        func duplicateEmail() async throws {
            try await withApp { app in
                try await app.registerUser(email: "dup@example.com")
                let res = try await app.send(.POST, "api/v1/auth/register", token: nil,
                                             body: RegisterBody(email: "DUP@example.com"))
                #expect(res.status == .conflict)
            }
        }

        @Test("Weak passwords and invalid emails are rejected")
        func registrationValidation() async throws {
            try await withApp { app in
                let weak = try await app.send(.POST, "api/v1/auth/register", token: nil,
                                              body: RegisterBody(email: "weak@example.com", password: "password"))
                #expect(weak.status == .unprocessableEntity)

                let badEmail = try await app.send(.POST, "api/v1/auth/register", token: nil,
                                                  body: RegisterBody(email: "not-an-email"))
                #expect(badEmail.status == .badRequest)
            }
        }

        @Test("Login rejects a wrong password and accepts the right one")
        func login() async throws {
            try await withApp { app in
                try await app.registerUser(email: "login@example.com")

                let wrong = try await app.send(.POST, "api/v1/auth/login", token: nil,
                                               body: LoginBody(email: "login@example.com", password: "WrongPass1"))
                #expect(wrong.status == .unauthorized)

                let unknown = try await app.send(.POST, "api/v1/auth/login", token: nil,
                                                 body: LoginBody(email: "nobody@example.com"))
                #expect(unknown.status == .unauthorized)

                let ok = try await app.send(.POST, "api/v1/auth/login", token: nil,
                                            body: LoginBody(email: "LOGIN@example.com"))
                #expect(ok.status == .ok)
            }
        }

        @Test("Only a SHA-256 digest of the token is stored")
        func tokensAreHashedAtRest() async throws {
            try await withApp { app in
                let session = try await app.registerUser()
                let stored = try await UserToken.query(on: app.db).all()
                #expect(stored.count == 1)
                #expect(stored.first?.tokenHash == UserToken.hash(session.token))
                #expect(stored.first?.tokenHash != session.token)
            }
        }

        @Test("Logout revokes the current token")
        func logout() async throws {
            try await withApp { app in
                let session = try await app.registerUser()
                #expect(try await app.send(.POST, "api/v1/auth/logout", token: session.token).status == .noContent)
                #expect(try await app.send(.GET, "api/v1/users/me", token: session.token).status == .unauthorized)
            }
        }

        @Test("Expired tokens are rejected")
        func expiredToken() async throws {
            try await withApp { app in
                let session = try await app.registerUser()
                let token = try #require(try await UserToken.query(on: app.db).first())
                token.expiresAt = Date().addingTimeInterval(-60)
                try await token.save(on: app.db)

                #expect(try await app.send(.GET, "api/v1/users/me", token: session.token).status == .unauthorized)
            }
        }

        @Test("Protected endpoints require authentication")
        func protectedEndpoints() async throws {
            try await withApp { app in
                for path in ["api/v1/users/me", "api/v1/moves", "api/v1/notes", "api/v1/dashboard"] {
                    #expect(try await app.send(.GET, path).status == .unauthorized, "\(path) must require auth")
                }
                #expect(try await app.send(.GET, "api/v1/moves", token: "garbage").status == .unauthorized)
            }
        }

        @Test("Changing the password revokes all other sessions")
        func changePassword() async throws {
            try await withApp { app in
                let first = try await app.registerUser(email: "pw@example.com")
                let secondRes = try await app.send(.POST, "api/v1/auth/login", token: nil, body: LoginBody(email: "pw@example.com"))
                let second = try secondRes.content.decode(AuthResponse.self)

                struct Body: Content { let currentPassword: String; let newPassword: String }
                let res = try await app.send(.PUT, "api/v1/users/me/password", token: first.token,
                                             body: Body(currentPassword: testPassword, newPassword: "NewPassword456"))
                #expect(res.status == .noContent)

                #expect(try await app.send(.GET, "api/v1/users/me", token: first.token).status == .ok)
                #expect(try await app.send(.GET, "api/v1/users/me", token: second.token).status == .unauthorized)

                let relogin = try await app.send(.POST, "api/v1/auth/login", token: nil,
                                                 body: LoginBody(email: "pw@example.com", password: "NewPassword456"))
                #expect(relogin.status == .ok)
            }
        }

        @Test("Deleting the account requires the password and removes owned data")
        func deleteAccount() async throws {
            try await withApp { app in
                let session = try await app.registerUser()
                let move = MoveInput(title: "Move", moveDate: futureMoveDate(), fromLocation: "A", toLocation: "B")
                #expect(try await app.send(.POST, "api/v1/moves", token: session.token, body: move).status == .created)

                struct Body: Content { let password: String }
                let wrong = try await app.send(.DELETE, "api/v1/users/me", token: session.token, body: Body(password: "nope"))
                #expect(wrong.status == .unauthorized)

                let ok = try await app.send(.DELETE, "api/v1/users/me", token: session.token, body: Body(password: testPassword))
                #expect(ok.status == .noContent)
                #expect(try await User.query(on: app.db).count() == 0)
                #expect(try await Move.query(on: app.db).count() == 0)
                #expect(try await MoveTask.query(on: app.db).count() == 0)
                #expect(try await UserToken.query(on: app.db).count() == 0)
            }
        }

        @Test("Admins can deactivate users, which revokes their sessions")
        func adminDeactivation() async throws {
            try await withApp { app in
                let adminToken = try await app.adminToken()
                let user = try await app.registerUser()

                struct Body: Content { let isActive: Bool }
                let userPath = "api/v1/admin/users/\(user.user.id)"
                #expect(try await app.send(.PATCH, userPath, token: user.token, body: Body(isActive: false)).status == .forbidden)
                #expect(try await app.send(.PATCH, userPath, token: adminToken, body: Body(isActive: false)).status == .ok)
                #expect(try await app.send(.GET, "api/v1/users/me", token: user.token).status == .unauthorized)
            }
        }
    }
}
