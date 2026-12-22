import Vapor

// MARK: - Moves

struct MoveInput: Content, Validatable {
    var title: String
    var moveDate: Date
    var fromLocation: String
    var toLocation: String
    var status: Move.Status?
    var budget: Double?
    var companyID: UUID?
    var neighborhoodID: UUID?
    /// Only honoured on creation: pre-fills the move with a Dutch relocation checklist.
    var generateChecklist: Bool?

    static func validations(_ validations: inout Validations) {
        validations.add("title", as: String.self, is: .count(1...120))
        validations.add("fromLocation", as: String.self, is: .count(1...200))
        validations.add("toLocation", as: String.self, is: .count(1...200))
        validations.add("budget", as: Double?.self, is: .nil || .range(0...1_000_000), required: false)
    }
}

struct MoveResponse: Content {
    let id: UUID
    let title: String
    let moveDate: Date
    let fromLocation: String
    let toLocation: String
    let status: Move.Status
    let budget: Double?
    let companyID: UUID?
    let neighborhoodID: UUID?
    let taskCount: Int
    let completedTaskCount: Int
    /// 0...1
    let progress: Double
    let createdAt: Date?
    let updatedAt: Date?

    init(_ move: Move, tasks: [MoveTask]) throws {
        self.id = try move.requireID()
        self.title = move.title
        self.moveDate = move.moveDate
        self.fromLocation = move.fromLocation
        self.toLocation = move.toLocation
        self.status = move.status
        self.budget = move.budget
        self.companyID = move.$company.id
        self.neighborhoodID = move.$neighborhood.id
        self.taskCount = tasks.count
        self.completedTaskCount = tasks.filter(\.isCompleted).count
        self.progress = tasks.isEmpty ? 0 : Double(completedTaskCount) / Double(taskCount)
        self.createdAt = move.createdAt
        self.updatedAt = move.updatedAt
    }
}

struct MoveDetailResponse: Content {
    let move: MoveResponse
    let tasks: [TaskResponse]
    let company: CompanyResponse?
    let neighborhood: NeighborhoodResponse?
}

// MARK: - Tasks

struct TaskInput: Content, Validatable {
    var title: String
    var description: String?
    var category: MoveTask.Category?
    var priority: MoveTask.Priority?
    var dueDate: Date?
    var isCompleted: Bool?

    static func validations(_ validations: inout Validations) {
        validations.add("title", as: String.self, is: .count(1...200))
        validations.add("description", as: String?.self, is: .nil || .count(...2000), required: false)
    }
}

struct TaskCompletionInput: Content {
    var isCompleted: Bool
}

struct TaskResponse: Content {
    let id: UUID
    let moveID: UUID
    let title: String
    let description: String?
    let category: MoveTask.Category
    let priority: MoveTask.Priority
    let dueDate: Date?
    let isCompleted: Bool
    let completedAt: Date?
    let createdAt: Date?
    let updatedAt: Date?

    init(_ task: MoveTask) throws {
        self.id = try task.requireID()
        self.moveID = task.$move.id
        self.title = task.title
        self.description = task.details
        self.category = task.category
        self.priority = task.priority
        self.dueDate = task.dueDate
        self.isCompleted = task.isCompleted
        self.completedAt = task.completedAt
        self.createdAt = task.createdAt
        self.updatedAt = task.updatedAt
    }
}

/// A task together with the move it belongs to, for cross-move views like "upcoming tasks".
struct UpcomingTaskResponse: Content {
    let task: TaskResponse
    let moveTitle: String
}

// MARK: - Notes

struct NoteInput: Content, Validatable {
    var title: String
    var content: String
    var category: Note.Category?
    var isPinned: Bool?
    var moveID: UUID?

    static func validations(_ validations: inout Validations) {
        validations.add("title", as: String.self, is: .count(1...200))
        validations.add("content", as: String.self, is: .count(1...10_000))
    }
}

struct NoteResponse: Content {
    let id: UUID
    let moveID: UUID?
    let title: String
    let content: String
    let category: Note.Category
    let isPinned: Bool
    let createdAt: Date?
    let updatedAt: Date?

    init(_ note: Note) throws {
        self.id = try note.requireID()
        self.moveID = note.$move.id
        self.title = note.title
        self.content = note.content
        self.category = note.category
        self.isPinned = note.isPinned
        self.createdAt = note.createdAt
        self.updatedAt = note.updatedAt
    }
}

// MARK: - Dashboard

struct DashboardResponse: Content {
    let moveCount: Int
    let activeMoveCount: Int
    let taskCount: Int
    let completedTaskCount: Int
    let overdueTaskCount: Int
    let noteCount: Int
    let nextMove: MoveResponse?
    let upcomingTasks: [UpcomingTaskResponse]
}
