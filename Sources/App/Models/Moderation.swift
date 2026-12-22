import Fluent
import Vapor

/// A request by a company representative to take over (claim) a listing.
/// Approved by an administrator after checking the KvK number against the public register.
final class CompanyClaim: Model, @unchecked Sendable {
    static let schema = "company_claims"

    enum Status: String, Codable, Sendable, CaseIterable {
        case pending
        case approved
        case rejected
    }

    @ID(key: .id)
    var id: UUID?

    @Parent(key: "company_id")
    var company: Company

    @Parent(key: "user_id")
    var user: User

    @Field(key: "kvk_number")
    var kvkNumber: String

    /// The claimant's role at the company, e.g. "Owner" or "Office manager".
    @Field(key: "job_title")
    var jobTitle: String

    @OptionalField(key: "message")
    var message: String?

    @Field(key: "status")
    var status: Status

    @OptionalParent(key: "reviewed_by_id")
    var reviewedBy: User?

    @OptionalField(key: "reviewed_at")
    var reviewedAt: Date?

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    init() {}

    init(companyID: Company.IDValue, userID: User.IDValue, kvkNumber: String, jobTitle: String, message: String?) {
        self.$company.id = companyID
        self.$user.id = userID
        self.kvkNumber = kvkNumber
        self.jobTitle = jobTitle
        self.message = message
        self.status = .pending
    }
}

/// A user's report that a review breaks the review policy (EU Omnibus / DSA notice-and-action).
final class ReviewReport: Model, @unchecked Sendable {
    static let schema = "review_reports"

    enum Reason: String, Codable, Sendable, CaseIterable {
        case fake
        case offensive
        case spam
        case conflictOfInterest = "conflict_of_interest"
        case personalData = "personal_data"
        case other
    }

    enum Status: String, Codable, Sendable, CaseIterable {
        case open
        case dismissed
        case actioned
    }

    @ID(key: .id)
    var id: UUID?

    @Parent(key: "review_id")
    var review: CompanyReview

    @Parent(key: "reporter_id")
    var reporter: User

    @Field(key: "reason")
    var reason: Reason

    @OptionalField(key: "details")
    var details: String?

    @Field(key: "status")
    var status: Status

    @OptionalField(key: "resolved_at")
    var resolvedAt: Date?

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    init() {}

    init(reviewID: CompanyReview.IDValue, reporterID: User.IDValue, reason: Reason, details: String?) {
        self.$review.id = reviewID
        self.$reporter.id = reporterID
        self.reason = reason
        self.details = details
        self.status = .open
    }
}
