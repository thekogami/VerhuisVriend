import Fluent
import Vapor

/// A user's review of a moving company. A user can review each company at most once
/// (enforced by a composite unique constraint); posting again updates the existing review.
final class CompanyReview: Model, @unchecked Sendable {
    static let schema = "company_reviews"

    @ID(key: .id)
    var id: UUID?

    @Parent(key: "company_id")
    var company: Company

    @Parent(key: "user_id")
    var user: User

    /// 1–5 stars.
    @Field(key: "rating")
    var rating: Int

    @OptionalField(key: "comment")
    var comment: String?

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?

    init() {}

    init(id: UUID? = nil, companyID: Company.IDValue, userID: User.IDValue, rating: Int, comment: String?) {
        self.id = id
        self.$company.id = companyID
        self.$user.id = userID
        self.rating = rating
        self.comment = comment
    }
}
