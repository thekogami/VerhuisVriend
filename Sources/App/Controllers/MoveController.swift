import Fluent
import Vapor

/// The move planner. Every query is scoped to the authenticated user: a move that belongs to
/// someone else is reported as 404 (not 403) so identifiers cannot be probed.
struct MoveController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        let protected = routes.grouped(UserBearerAuthenticator(), User.guardMiddleware())

        protected.get("dashboard", use: dashboard)

        let moves = protected.grouped("moves")
        moves.get(use: index)
        moves.post(use: create)
        moves.group(":moveID") { move in
            move.get(use: show)
            move.put(use: update)
            move.delete(use: delete)

            move.get("tasks", use: listTasks)
            move.post("tasks", use: createTask)
            move.put("tasks", ":taskID", use: updateTask)
            move.patch("tasks", ":taskID", "completion", use: setTaskCompletion)
            move.delete("tasks", ":taskID", use: deleteTask)
        }
    }

    // MARK: - Moves

    @Sendable
    func index(req: Request) async throws -> [MoveResponse] {
        let userID = try req.auth.require(User.self).requireID()
        let moves = try await Move.query(on: req.db)
            .filter(\.$user.$id == userID)
            .sort(\.$moveDate, .ascending)
            .all()
        let tasksByMove = try await tasks(for: moves, on: req.db)
        return try moves.map { try MoveResponse($0, tasks: tasksByMove[$0.id!] ?? []) }
    }

    @Sendable
    func create(req: Request) async throws -> Response {
        let userID = try req.auth.require(User.self).requireID()
        let input = try await decodeMoveInput(req)

        let move = Move(
            userID: userID,
            title: try input.title.requiredText("title", maxLength: 120),
            moveDate: input.moveDate,
            fromLocation: try input.fromLocation.requiredText("fromLocation", maxLength: 200),
            toLocation: try input.toLocation.requiredText("toLocation", maxLength: 200),
            status: input.status ?? .planning,
            budget: input.budget,
            companyID: input.companyID,
            neighborhoodID: input.neighborhoodID
        )

        try await req.db.transaction { db in
            try await move.save(on: db)
            if input.generateChecklist ?? true {
                try await MoveChecklist.tasks(for: move.requireID(), moveDate: move.moveDate).create(on: db)
            }
        }

        return try await detail(for: move, on: req).encodeResponse(status: .created, for: req)
    }

    @Sendable
    func show(req: Request) async throws -> MoveDetailResponse {
        try await detail(for: findOwnedMove(req), on: req)
    }

    @Sendable
    func update(req: Request) async throws -> MoveResponse {
        let move = try await findOwnedMove(req)
        let input = try await decodeMoveInput(req)

        move.title = try input.title.requiredText("title", maxLength: 120)
        move.moveDate = input.moveDate
        move.fromLocation = try input.fromLocation.requiredText("fromLocation", maxLength: 200)
        move.toLocation = try input.toLocation.requiredText("toLocation", maxLength: 200)
        move.status = input.status ?? move.status
        move.budget = input.budget
        move.$company.id = input.companyID
        move.$neighborhood.id = input.neighborhoodID
        try await move.save(on: req.db)

        let tasks = try await move.$tasks.query(on: req.db).all()
        return try MoveResponse(move, tasks: tasks)
    }

    @Sendable
    func delete(req: Request) async throws -> HTTPStatus {
        // Tasks and move-specific notes are removed by ON DELETE CASCADE.
        try await findOwnedMove(req).delete(on: req.db)
        return .noContent
    }

    // MARK: - Tasks

    @Sendable
    func listTasks(req: Request) async throws -> [TaskResponse] {
        let move = try await findOwnedMove(req)
        return try await orderedTasks(of: move, on: req.db).map { try TaskResponse($0) }
    }

    @Sendable
    func createTask(req: Request) async throws -> Response {
        let move = try await findOwnedMove(req)
        try TaskInput.validate(content: req)
        let input = try req.content.decode(TaskInput.self)

        let task = MoveTask(
            moveID: try move.requireID(),
            title: try input.title.requiredText("title", maxLength: 200),
            details: try input.description.optionalText("description", maxLength: 2000),
            category: input.category ?? .other,
            priority: input.priority ?? .medium,
            dueDate: input.dueDate,
            isCompleted: input.isCompleted ?? false
        )
        try await task.save(on: req.db)
        return try await TaskResponse(task).encodeResponse(status: .created, for: req)
    }

    @Sendable
    func updateTask(req: Request) async throws -> TaskResponse {
        let task = try await findOwnedTask(req)
        try TaskInput.validate(content: req)
        let input = try req.content.decode(TaskInput.self)

        task.title = try input.title.requiredText("title", maxLength: 200)
        task.details = try input.description.optionalText("description", maxLength: 2000)
        task.category = input.category ?? task.category
        task.priority = input.priority ?? task.priority
        task.dueDate = input.dueDate
        if let isCompleted = input.isCompleted {
            task.setCompleted(isCompleted)
        }
        try await task.save(on: req.db)
        return try TaskResponse(task)
    }

    @Sendable
    func setTaskCompletion(req: Request) async throws -> TaskResponse {
        let task = try await findOwnedTask(req)
        let input = try req.content.decode(TaskCompletionInput.self)
        task.setCompleted(input.isCompleted)
        try await task.save(on: req.db)
        return try TaskResponse(task)
    }

    @Sendable
    func deleteTask(req: Request) async throws -> HTTPStatus {
        try await findOwnedTask(req).delete(on: req.db)
        return .noContent
    }

    // MARK: - Dashboard

    /// GET /dashboard: aggregated overview for the signed-in user.
    @Sendable
    func dashboard(req: Request) async throws -> DashboardResponse {
        let userID = try req.auth.require(User.self).requireID()
        let startOfToday = Calendar.utc.startOfDay(for: Date())

        let moves = try await Move.query(on: req.db)
            .filter(\.$user.$id == userID)
            .sort(\.$moveDate, .ascending)
            .all()
        let tasksByMove = try await tasks(for: moves, on: req.db)
        let allTasks = tasksByMove.values.flatMap { $0 }
        let noteCount = try await Note.query(on: req.db).filter(\.$user.$id == userID).count()

        let active = moves.filter { $0.status == .planning || $0.status == .inProgress }
        let nextMove = active.first { $0.moveDate >= startOfToday } ?? active.last
        let titles = Dictionary(uniqueKeysWithValues: moves.compactMap { move in move.id.map { ($0, move.title) } })

        let open = allTasks.filter { !$0.isCompleted }
        let upcoming = open
            .filter { $0.dueDate != nil }
            .sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
            .prefix(6)

        return DashboardResponse(
            moveCount: moves.count,
            activeMoveCount: active.count,
            taskCount: allTasks.count,
            completedTaskCount: allTasks.count - open.count,
            overdueTaskCount: open.filter { ($0.dueDate ?? .distantFuture) < startOfToday }.count,
            noteCount: noteCount,
            nextMove: try nextMove.map { try MoveResponse($0, tasks: tasksByMove[$0.id!] ?? []) },
            upcomingTasks: try upcoming.map {
                UpcomingTaskResponse(task: try TaskResponse($0), moveTitle: titles[$0.$move.id] ?? "")
            }
        )
    }

    // MARK: - Helpers

    private func decodeMoveInput(_ req: Request) async throws -> MoveInput {
        try MoveInput.validate(content: req)
        let input = try req.content.decode(MoveInput.self)

        let year = Calendar.utc.component(.year, from: input.moveDate)
        guard (2000...2100).contains(year) else {
            throw Abort(.unprocessableEntity, reason: "moveDate is out of range.")
        }
        if let companyID = input.companyID,
           try await Company.query(on: req.db).filter(\.$id == companyID).filter(\.$status == .approved).count() == 0 {
            throw Abort(.unprocessableEntity, reason: "companyID does not reference an existing company.")
        }
        if let neighborhoodID = input.neighborhoodID, try await Neighborhood.find(neighborhoodID, on: req.db) == nil {
            throw Abort(.unprocessableEntity, reason: "neighborhoodID does not reference an existing neighborhood.")
        }
        return input
    }

    private func findOwnedMove(_ req: Request) async throws -> Move {
        let userID = try req.auth.require(User.self).requireID()
        guard let move = try await Move.query(on: req.db)
            .filter(\.$id == req.uuidParameter("moveID"))
            .filter(\.$user.$id == userID)
            .first()
        else {
            throw Abort(.notFound, reason: "Move not found.")
        }
        return move
    }

    private func findOwnedTask(_ req: Request) async throws -> MoveTask {
        let move = try await findOwnedMove(req)
        guard let task = try await MoveTask.query(on: req.db)
            .filter(\.$id == req.uuidParameter("taskID"))
            .filter(\.$move.$id == move.requireID())
            .first()
        else {
            throw Abort(.notFound, reason: "Task not found.")
        }
        return task
    }

    /// Loads tasks for many moves with a single `IN (...)` query, grouped by move.
    private func tasks(for moves: [Move], on db: any Database) async throws -> [UUID: [MoveTask]] {
        let ids = moves.compactMap(\.id)
        guard !ids.isEmpty else { return [:] }
        let tasks = try await MoveTask.query(on: db).filter(\.$move.$id ~~ ids).all()
        return Dictionary(grouping: tasks, by: { $0.$move.id })
    }

    /// Open tasks first, then by due date (undated last), then by title.
    private func orderedTasks(of move: Move, on db: any Database) async throws -> [MoveTask] {
        try await move.$tasks.query(on: db).all().sorted { lhs, rhs in
            if lhs.isCompleted != rhs.isCompleted { return !lhs.isCompleted }
            let l = lhs.dueDate ?? .distantFuture
            let r = rhs.dueDate ?? .distantFuture
            if l != r { return l < r }
            return lhs.title < rhs.title
        }
    }

    private func detail(for move: Move, on req: Request) async throws -> MoveDetailResponse {
        let tasks = try await orderedTasks(of: move, on: req.db)
        let company = try await move.$company.get(on: req.db)
        let neighborhood = try await move.$neighborhood.get(on: req.db)
        return MoveDetailResponse(
            move: try MoveResponse(move, tasks: tasks),
            tasks: try tasks.map { try TaskResponse($0) },
            company: try company.map { try CompanyResponse($0) },
            neighborhood: try neighborhood.map { try NeighborhoodResponse($0) }
        )
    }
}
