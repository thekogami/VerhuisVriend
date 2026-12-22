@testable import App
import Fluent
import Testing
import XCTVapor

extension APITests {
    @Suite("Move planner")
    struct PlannerTests {
        @Test("Creating a move generates the Dutch relocation checklist")
        func createMoveWithChecklist() async throws {
            try await withApp { app in
                let session = try await app.registerUser()
                let input = MoveInput(title: "To Utrecht", moveDate: futureMoveDate(), fromLocation: "Amsterdam", toLocation: "Utrecht")

                let res = try await app.send(.POST, "api/v1/moves", token: session.token, body: input)
                #expect(res.status == .created)
                let detail = try res.content.decode(MoveDetailResponse.self)
                #expect(detail.move.status == .planning)
                #expect(detail.tasks.count == MoveChecklist.template.count)
                #expect(detail.move.progress == 0)
            }
        }

        @Test("Checklist generation can be skipped")
        func createMoveWithoutChecklist() async throws {
            try await withApp { app in
                let session = try await app.registerUser()
                var input = MoveInput(title: "Empty", moveDate: futureMoveDate(), fromLocation: "A", toLocation: "B")
                input.generateChecklist = false

                let detail = try await app.send(.POST, "api/v1/moves", token: session.token, body: input)
                    .content.decode(MoveDetailResponse.self)
                #expect(detail.tasks.isEmpty)
            }
        }

        @Test("Completing tasks updates progress and the dashboard")
        func taskCompletion() async throws {
            try await withApp { app in
                let session = try await app.registerUser()
                var input = MoveInput(title: "Move", moveDate: futureMoveDate(), fromLocation: "A", toLocation: "B")
                input.generateChecklist = false
                let move = try await app.send(.POST, "api/v1/moves", token: session.token, body: input)
                    .content.decode(MoveDetailResponse.self).move

                let tasksPath = "api/v1/moves/\(move.id)/tasks"
                let first = try await app.send(.POST, tasksPath, token: session.token, body: TaskInput(title: "Pack books"))
                    .content.decode(TaskResponse.self)
                _ = try await app.send(.POST, tasksPath, token: session.token, body: TaskInput(title: "Book van", priority: .high))

                let toggled = try await app.send(.PATCH, "\(tasksPath)/\(first.id)/completion", token: session.token,
                                                 body: TaskCompletionInput(isCompleted: true))
                #expect(toggled.status == .ok)
                let task = try toggled.content.decode(TaskResponse.self)
                #expect(task.isCompleted)
                #expect(task.completedAt != nil)

                let detail = try await app.send(.GET, "api/v1/moves/\(move.id)", token: session.token)
                    .content.decode(MoveDetailResponse.self)
                #expect(detail.move.completedTaskCount == 1)
                #expect(detail.move.progress == 0.5)
                // Open tasks are listed first.
                #expect(detail.tasks.first?.isCompleted == false)

                let dashboard = try await app.send(.GET, "api/v1/dashboard", token: session.token)
                    .content.decode(DashboardResponse.self)
                #expect(dashboard.moveCount == 1)
                #expect(dashboard.taskCount == 2)
                #expect(dashboard.completedTaskCount == 1)
                #expect(dashboard.nextMove?.id == move.id)
            }
        }

        @Test("Users cannot read or modify each other's moves, tasks or notes")
        func ownershipIsEnforced() async throws {
            try await withApp { app in
                let alice = try await app.registerUser(email: "alice@example.com")
                let bob = try await app.registerUser(email: "bob@example.com")

                let move = try await app.send(.POST, "api/v1/moves", token: alice.token,
                                              body: MoveInput(title: "Alice's move", moveDate: futureMoveDate(), fromLocation: "A", toLocation: "B"))
                    .content.decode(MoveDetailResponse.self)
                let movePath = "api/v1/moves/\(move.move.id)"
                let taskID = try #require(move.tasks.first?.id)

                let result1 = try await app.send(.GET, movePath, token: bob.token).status
                #expect(result1 == .notFound)
                let result2 = try await app.send(.DELETE, movePath, token: bob.token).status
                #expect(result2 == .notFound)
                let result3 = try await app.send(.PATCH, "\(movePath)/tasks/\(taskID)/completion", token: bob.token, body: TaskCompletionInput(isCompleted: true)).status
                #expect(result3 == .notFound)
                let result4 = try await app.send(.GET, "api/v1/moves", token: bob.token).content.decode([MoveResponse].self)
                #expect(result4.isEmpty)

                // Bob cannot attach a note to Alice's move.
                let note = NoteInput(title: "Sneaky", content: "x", moveID: move.move.id)
                let result5 = try await app.send(.POST, "api/v1/notes", token: bob.token, body: note).status
                #expect(result5 == .unprocessableEntity)

                // Alice's note is invisible to Bob.
                let aliceNote = try await app.send(.POST, "api/v1/notes", token: alice.token,
                                                   body: NoteInput(title: "Mine", content: "secret", moveID: move.move.id))
                    .content.decode(NoteResponse.self)
                let result6 = try await app.send(.GET, "api/v1/notes/\(aliceNote.id)", token: bob.token).status
                #expect(result6 == .notFound)
                let result7 = try await app.send(.GET, "api/v1/notes", token: bob.token).content.decode([NoteResponse].self)
                #expect(result7.isEmpty)

                // Alice still has full access.
                let result8 = try await app.send(.GET, movePath, token: alice.token).status
                #expect(result8 == .ok)
            }
        }

        @Test("Deleting a move cascades to its tasks and notes")
        func deleteMoveCascades() async throws {
            try await withApp { app in
                let session = try await app.registerUser()
                let move = try await app.send(.POST, "api/v1/moves", token: session.token,
                                              body: MoveInput(title: "M", moveDate: futureMoveDate(), fromLocation: "A", toLocation: "B"))
                    .content.decode(MoveDetailResponse.self).move
                _ = try await app.send(.POST, "api/v1/notes", token: session.token,
                                       body: NoteInput(title: "N", content: "c", moveID: move.id))

                let result9 = try await app.send(.DELETE, "api/v1/moves/\(move.id)", token: session.token).status
                #expect(result9 == .noContent)
                let result10 = try await MoveTask.query(on: app.db).count()
                #expect(result10 == 0)
                let result11 = try await Note.query(on: app.db).count()
                #expect(result11 == 0)
            }
        }

        @Test("Malformed identifiers return 400, not 500")
        func malformedIdentifier() async throws {
            try await withApp { app in
                let session = try await app.registerUser()
                let result12 = try await app.send(.GET, "api/v1/moves/not-a-uuid", token: session.token).status
                #expect(result12 == .badRequest)
            }
        }

        @Test("Notes can be filtered by category and searched")
        func notesFiltering() async throws {
            try await withApp { app in
                let session = try await app.registerUser()
                _ = try await app.send(.POST, "api/v1/notes", token: session.token,
                                       body: NoteInput(title: "Call landlord", content: "About the deposit", category: .reminder))
                _ = try await app.send(.POST, "api/v1/notes", token: session.token,
                                       body: NoteInput(title: "Ideas", content: "Plants for the balcony"))

                let reminders = try await app.send(.GET, "api/v1/notes?category=reminder", token: session.token)
                    .content.decode([NoteResponse].self)
                #expect(reminders.map(\.title) == ["Call landlord"])

                let search = try await app.send(.GET, "api/v1/notes?q=BALCONY", token: session.token)
                    .content.decode([NoteResponse].self)
                #expect(search.map(\.title) == ["Ideas"])

                let result13 = try await app.send(.GET, "api/v1/notes?category=bogus", token: session.token).status
                #expect(result13 == .badRequest)
            }
        }
    }
}
