import Fluent
import Vapor

final class Neighborhood: Model, @unchecked Sendable {
    static let schema = "neighborhoods"

    @ID(key: .id)
    var id: UUID?

    @Field(key: "name")
    var name: String

    @Field(key: "city")
    var city: String

    @OptionalField(key: "description")
    var details: String?

    @Field(key: "latitude")
    var latitude: Double

    @Field(key: "longitude")
    var longitude: Double

    /// Overall rating from a student's perspective (1–5).
    @OptionalField(key: "student_rating")
    var studentRating: Double?

    /// Average monthly rent for a student room, in EUR.
    @OptionalField(key: "average_rent")
    var averageRent: Double?

    /// Distance to the nearest university campus, in km.
    @OptionalField(key: "university_distance")
    var universityDistance: Double?

    /// Public transport accessibility (1–5).
    @OptionalField(key: "transport_score")
    var transportScore: Int?

    /// Safety rating (1–5).
    @OptionalField(key: "safety_rating")
    var safetyRating: Double?

    /// Stored as a native Postgres `text[]`.
    @Field(key: "amenities")
    var amenities: [String]

    /// Stored as a native Postgres `text[]`.
    @Field(key: "tags")
    var tags: [String]

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?

    init() {}

    init(
        id: UUID? = nil,
        name: String,
        city: String,
        details: String? = nil,
        latitude: Double,
        longitude: Double,
        studentRating: Double? = nil,
        averageRent: Double? = nil,
        universityDistance: Double? = nil,
        transportScore: Int? = nil,
        safetyRating: Double? = nil,
        amenities: [String] = [],
        tags: [String] = []
    ) {
        self.id = id
        self.name = name
        self.city = city
        self.details = details
        self.latitude = latitude
        self.longitude = longitude
        self.studentRating = studentRating
        self.averageRent = averageRent
        self.universityDistance = universityDistance
        self.transportScore = transportScore
        self.safetyRating = safetyRating
        self.amenities = amenities
        self.tags = tags
    }
}
