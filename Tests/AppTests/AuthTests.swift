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
                let result1 = try me.content.decode(UserResponse.self).id
                #expect(result1 == session.user.id)
            }
        }

        @Test("Registration requires accepting the terms and records the accepted version")
        func termsAcceptance() async throws {
            try await withApp { app in
                var body = RegisterBody(email: "terms@example.com")
                body.acceptTerms = false
                let refused = try await app.send(.POST, "api/v1/auth/register", token: nil, body: body).status
                #expect(refused == .unprocessableEntity)

                try await app.registerUser(email: "terms@example.com")
                let userLookup = try await User.query(on: app.db).filter(\.$email == "terms@example.com").first()
                let user = try #require(userLookup)
                #expect(user.termsVersion == app.appConfig.termsVersion)
                #expect(user.termsAcceptedAt != nil)
            }
        }

        @Test("Users can export all their personal data as a JSON download")
        func dataExport() async throws {
            try await withApp { app in
                let session = try await app.registerUser(email: "export@example.com")
                let move = MoveInput(title: "To Utrecht", moveDate: futureMoveDate(), fromLocation: "A", toLocation: "B",
                                     generateChecklist: true)
                let created = try await app.send(.POST, "api/v1/moves", token: session.token, body: move).status
                #expect(created == .created)

                let res = try await app.send(.GET, "api/v1/users/me/export", token: session.token)
                #expect(res.status == .ok)
                #expect(res.headers.first(name: .contentDisposition)?.contains("attachment") == true)
                let export = try res.content.decode(DataExportResponse.self)
                #expect(export.profile.email == "export@example.com")
                #expect(export.moves.count == 1)
                #expect(export.moves.first?.tasks.isEmpty == false)
                #expect(export.sessions.count == 1)

                let anonymous = try await app.send(.GET, "api/v1/users/me/export").status
                #expect(anonymous == .unauthorized)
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
                let result2 = try await app.send(.POST, "api/v1/auth/logout", token: session.token).status
                #expect(result2 == .noContent)
                let result3 = try await app.send(.GET, "api/v1/users/me", token: session.token).status
                #expect(result3 == .unauthorized)
            }
        }

        @Test("Expired tokens are rejected")
        func expiredToken() async throws {
            try await withApp { app in
                let session = try await app.registerUser()
                let tokenLookup = try await UserToken.query(on: app.db).first()
                let token = try #require(tokenLookup)
                token.expiresAt = Date().addingTimeInterval(-60)
                try await token.save(on: app.db)

                let result4 = try await app.send(.GET, "api/v1/users/me", token: session.token).status
                #expect(result4 == .unauthorized)
            }
        }

        @Test("Protected endpoints require authentication")
        func protectedEndpoints() async throws {
            try await withApp { app in
                for path in ["api/v1/users/me", "api/v1/moves", "api/v1/notes", "api/v1/dashboard"] {
                    let result5 = try await app.send(.GET, path).status
                    #expect(result5 == .unauthorized, "\(path) must require auth")
                }
                let result6 = try await app.send(.GET, "api/v1/moves", token: "garbage").status
                #expect(result6 == .unauthorized)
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

                let result7 = try await app.send(.GET, "api/v1/users/me", token: first.token).status
                #expect(result7 == .ok)
                let result8 = try await app.send(.GET, "api/v1/users/me", token: second.token).status
                #expect(result8 == .unauthorized)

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
                let result9 = try await app.send(.POST, "api/v1/moves", token: session.token, body: move).status
                #expect(result9 == .created)

                struct Body: Content { let password: String }
                let wrong = try await app.send(.DELETE, "api/v1/users/me", token: session.token, body: Body(password: "nope"))
                #expect(wrong.status == .unauthorized)

                let ok = try await app.send(.DELETE, "api/v1/users/me", token: session.token, body: Body(password: testPassword))
                #expect(ok.status == .noContent)
                let result10 = try await User.query(on: app.db).count()
                #expect(result10 == 0)
                let result11 = try await Move.query(on: app.db).count()
                #expect(result11 == 0)
                let result12 = try await MoveTask.query(on: app.db).count()
                #expect(result12 == 0)
                let result13 = try await UserToken.query(on: app.db).count()
                #expect(result13 == 0)
            }
        }

        @Test("Admins can deactivate users, which revokes their sessions")
        func adminDeactivation() async throws {
            try await withApp { app in
                let adminToken = try await app.adminToken()
                let user = try await app.registerUser()

                struct Body: Content { let isActive: Bool }
                let userPath = "api/v1/admin/users/\(user.user.id)"
                let result14 = try await app.send(.PATCH, userPath, token: user.token, body: Body(isActive: false)).status
                #expect(result14 == .forbidden)
                let result15 = try await app.send(.PATCH, userPath, token: adminToken, body: Body(isActive: false)).status
                #expect(result15 == .ok)
                let result16 = try await app.send(.GET, "api/v1/users/me", token: user.token).status
                #expect(result16 == .unauthorized)
            }
        }
    }
}
