import Fluent
import Vapor

/// A planned relocation owned by a single user. Tasks and notes hang off a move.
final class Move: Model, @unchecked Sendable {
    static let schema = "moves"

    enum Status: String, Codable, Sendable, CaseIterable {
        case planning
        case inProgress = "in_progress"
        case completed
        case cancelled
    }

    @ID(key: .id)
    var id: UUID?

    @Parent(key: "user_id")
    var user: User

    @Field(key: "title")
    var title: String

    @Field(key: "move_date")
    var moveDate: Date

    @Field(key: "from_location")
    var fromLocation: String

    @Field(key: "to_location")
    var toLocation: String

    @Field(key: "status")
    var status: Status

    /// Planned budget in EUR.
    @OptionalField(key: "budget")
    var budget: Double?

    @OptionalParent(key: "company_id")
    var company: Company?

    @OptionalParent(key: "neighborhood_id")
    var neighborhood: Neighborhood?

    @Children(for: \.$move)
    var tasks: [MoveTask]

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?

    init() {}

    init(
        id: UUID? = nil,
        userID: User.IDValue,
        title: String,
        moveDate: Date,
        fromLocation: String,
        toLocation: String,
        status: Status = .planning,
        budget: Double? = nil,
        companyID: Company.IDValue? = nil,
        neighborhoodID: Neighborhood.IDValue? = nil
    ) {
        self.id = id
        self.$user.id = userID
        self.title = title
        self.moveDate = moveDate
        self.fromLocation = fromLocation
        self.toLocation = toLocation
        self.status = status
        self.budget = budget
        self.$company.id = companyID
        self.$neighborhood.id = neighborhoodID
    }
}
