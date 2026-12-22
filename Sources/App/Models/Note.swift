import Fluent
import Vapor

final class Note: Model, @unchecked Sendable {
    static let schema = "notes"

    enum Category: String, Codable, Sendable, CaseIterable {
        case general
        case task
        case reminder
        case checklist
    }

    @ID(key: .id)
    var id: UUID?

    @Parent(key: "user_id")
    var user: User

    @OptionalParent(key: "move_id")
    var move: Move?

    @Field(key: "title")
    var title: String

    @Field(key: "content")
    var content: String

    @Field(key: "category")
    var category: Category

    @Field(key: "is_pinned")
    var isPinned: Bool

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?

    init() {}

    init(
        id: UUID? = nil,
        userID: User.IDValue,
        moveID: Move.IDValue? = nil,
        title: String,
        content: String,
        category: Category = .general,
        isPinned: Bool = false
    ) {
        self.id = id
        self.$user.id = userID
        self.$move.id = moveID
        self.title = title
        self.content = content
        self.category = category
        self.isPinned = isPinned
    }
}
