import Fluent
import Vapor

/// A checklist item belonging to a move.
///
/// Named `MoveTask` (not `Task`) so it never shadows Swift Concurrency's `Task` type.
final class MoveTask: Model, @unchecked Sendable {
    static let schema = "move_tasks"

    enum Priority: String, Codable, Sendable, CaseIterable {
        case low
        case medium
        case high
    }

    enum Category: String, Codable, Sendable, CaseIterable {
        case administration
        case housing
        case packing
        case utilities
        case transport
        case finance
        case other
    }

    @ID(key: .id)
    var id: UUID?

    @Parent(key: "move_id")
    var move: Move

    @Field(key: "title")
    var title: String

    @OptionalField(key: "description")
    var details: String?

    @Field(key: "category")
    var category: Category

    @Field(key: "priority")
    var priority: Priority

    @OptionalField(key: "due_date")
    var dueDate: Date?

    @Field(key: "is_completed")
    var isCompleted: Bool

    @OptionalField(key: "completed_at")
    var completedAt: Date?

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?

    init() {}

    init(
        id: UUID? = nil,
        moveID: Move.IDValue,
        title: String,
        details: String? = nil,
        category: Category = .other,
        priority: Priority = .medium,
        dueDate: Date? = nil,
        isCompleted: Bool = false
    ) {
        self.id = id
        self.$move.id = moveID
        self.title = title
        self.details = details
        self.category = category
        self.priority = priority
        self.dueDate = dueDate
        self.isCompleted = isCompleted
        self.completedAt = isCompleted ? Date() : nil
    }

    /// Toggles completion while keeping `completedAt` consistent.
    func setCompleted(_ completed: Bool) {
        guard completed != isCompleted else { return }
        isCompleted = completed
        completedAt = completed ? Date() : nil
    }
}
