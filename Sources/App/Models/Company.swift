import Fluent
import Vapor

/// A real moving company. Listings come from three sources:
/// - OpenStreetMap imports (`import-companies`), shown as unverified until claimed;
/// - submissions by signed-in users, hidden until an administrator approves them;
/// - administrators.
/// A company representative can claim a listing; once an admin approves the claim the
/// listing is marked verified and the representative may edit it.
final class Company: Model, @unchecked Sendable {
    static let schema = "companies"

    enum Status: String, Codable, Sendable, CaseIterable {
        case pending
        case approved
        case rejected
    }

    enum Source: String, Codable, Sendable, CaseIterable {
        case openStreetMap = "osm"
        case submission
        case admin
    }

    @ID(key: .id)
    var id: UUID?

    @Field(key: "name")
    var name: String

    @OptionalField(key: "description")
    var details: String?

    @OptionalField(key: "email")
    var email: String?

    @OptionalField(key: "phone")
    var phone: String?

    @OptionalField(key: "website")
    var website: String?

    /// Street and house number.
    @OptionalField(key: "address")
    var address: String?

    @OptionalField(key: "postcode")
    var postcode: String?

    @OptionalField(key: "city")
    var city: String?

    @OptionalField(key: "latitude")
    var latitude: Double?

    @OptionalField(key: "longitude")
    var longitude: Double?

    /// Dutch Chamber of Commerce (KvK) number, 8 digits.
    @OptionalField(key: "kvk_number")
    var kvkNumber: String?

    /// Cities the company operates in (Postgres `text[]`).
    @Field(key: "service_areas")
    var serviceAreas: [String]

    @Field(key: "services_offered")
    var servicesOffered: [String]

    @Field(key: "languages_spoken")
    var languagesSpoken: [String]

    /// Indicative starting price in EUR, as published by the company itself.
    @OptionalField(key: "starting_price")
    var startingPrice: Double?

    @Field(key: "status")
    var status: Status

    @Field(key: "source")
    var source: Source

    /// OpenStreetMap element reference such as `node/123`; unique, used to re-import idempotently.
    @OptionalField(key: "osm_ref")
    var osmRef: String?

    /// Representative whose claim was approved. Only they (and admins) can edit the listing.
    @OptionalParent(key: "owner_id")
    var owner: User?

    @OptionalField(key: "verified_at")
    var verifiedAt: Date?

    @OptionalParent(key: "submitted_by_id")
    var submittedBy: User?

    /// Denormalised aggregate of visible `company_reviews.rating`, kept in sync transactionally.
    @OptionalField(key: "average_rating")
    var averageRating: Double?

    @Field(key: "review_count")
    var reviewCount: Int

    @Children(for: \.$company)
    var reviews: [CompanyReview]

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?

    init() {}

    init(id: UUID? = nil, name: String, status: Status, source: Source) {
        self.id = id
        self.name = name
        self.status = status
        self.source = source
        self.serviceAreas = []
        self.servicesOffered = []
        self.languagesSpoken = []
        self.averageRating = nil
        self.reviewCount = 0
    }

    var isVerified: Bool { verifiedAt != nil && $owner.id != nil }
}
