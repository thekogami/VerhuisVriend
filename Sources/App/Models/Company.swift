import Fluent
import Vapor

final class Company: Model, @unchecked Sendable {
    static let schema = "companies"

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

    @OptionalField(key: "address")
    var address: String?

    /// Cities the company operates in (Postgres `text[]`).
    @Field(key: "service_areas")
    var serviceAreas: [String]

    @Field(key: "services_offered")
    var servicesOffered: [String]

    @Field(key: "languages_spoken")
    var languagesSpoken: [String]

    /// Indicative starting price for a student move, in EUR.
    @OptionalField(key: "starting_price")
    var startingPrice: Double?

    /// Denormalised aggregate of `company_reviews.rating`, kept in sync transactionally.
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

    init(
        id: UUID? = nil,
        name: String,
        details: String? = nil,
        email: String? = nil,
        phone: String? = nil,
        website: String? = nil,
        address: String? = nil,
        serviceAreas: [String] = [],
        servicesOffered: [String] = [],
        languagesSpoken: [String] = [],
        startingPrice: Double? = nil
    ) {
        self.id = id
        self.name = name
        self.details = details
        self.email = email
        self.phone = phone
        self.website = website
        self.address = address
        self.serviceAreas = serviceAreas
        self.servicesOffered = servicesOffered
        self.languagesSpoken = languagesSpoken
        self.startingPrice = startingPrice
        self.averageRating = nil
        self.reviewCount = 0
    }
}
