import Fluent
import Vapor

/// A Dutch district (CBS "wijk"). Statistics come from the official CBS "Kerncijfers wijken en
/// buurten" dataset via the PDOK OGC API and are refreshed by `swift run App import-neighborhoods`.
/// Every statistic is optional: CBS suppresses values for small or water-only areas.
final class Neighborhood: Model, @unchecked Sendable {
    static let schema = "neighborhoods"

    @ID(key: .id)
    var id: UUID?

    /// Official CBS district code, e.g. `WK0363AA`. Natural key used by the importer.
    @Field(key: "code")
    var code: String

    @Field(key: "name")
    var name: String

    @Field(key: "municipality")
    var municipality: String

    /// CBS municipality code, e.g. `GM0363`.
    @Field(key: "municipality_code")
    var municipalityCode: String

    /// Optional editorial text written by an administrator. Never overwritten by imports.
    @OptionalField(key: "description")
    var details: String?

    /// Area-weighted centroid of the district polygon (WGS84).
    @Field(key: "latitude")
    var latitude: Double

    @Field(key: "longitude")
    var longitude: Double

    @OptionalField(key: "population")
    var population: Int?

    /// Inhabitants per km².
    @OptionalField(key: "population_density")
    var populationDensity: Int?

    /// Average WOZ (tax) value of homes, in EUR.
    @OptionalField(key: "average_home_value")
    var averageHomeValue: Int?

    @OptionalField(key: "rental_homes_pct")
    var rentalHomesPercentage: Int?

    @OptionalField(key: "owner_occupied_pct")
    var ownerOccupiedPercentage: Int?

    @OptionalField(key: "single_person_households_pct")
    var singlePersonHouseholdsPercentage: Int?

    @OptionalField(key: "age_15_24_pct")
    var age15To24Percentage: Int?

    @OptionalField(key: "age_25_44_pct")
    var age25To44Percentage: Int?

    /// Average road distances in km (CBS "nabijheid voorzieningen").
    @OptionalField(key: "train_station_km")
    var trainStationKm: Double?

    @OptionalField(key: "supermarket_km")
    var supermarketKm: Double?

    @OptionalField(key: "general_practitioner_km")
    var generalPractitionerKm: Double?

    @OptionalField(key: "primary_school_km")
    var primarySchoolKm: Double?

    @OptionalField(key: "daycare_km")
    var daycareKm: Double?

    /// Reference year of the statistics, e.g. 2024.
    @Field(key: "data_year")
    var dataYear: Int

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?

    init() {}

    init(code: String, name: String, municipality: String, municipalityCode: String,
         latitude: Double, longitude: Double, dataYear: Int) {
        self.code = code
        self.name = name
        self.municipality = municipality
        self.municipalityCode = municipalityCode
        self.latitude = latitude
        self.longitude = longitude
        self.dataYear = dataYear
    }
}
