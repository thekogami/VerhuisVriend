import Fluent
import Vapor

/// One district parsed from the PDOK "CBS Wijken en Buurten" OGC API.
struct NeighborhoodRecord: Equatable, Sendable {
    var code: String
    var name: String
    var municipality: String
    var municipalityCode: String
    var latitude: Double
    var longitude: Double
    var population: Int?
    var populationDensity: Int?
    var averageHomeValue: Int?
    var rentalHomesPercentage: Int?
    var ownerOccupiedPercentage: Int?
    var singlePersonHouseholdsPercentage: Int?
    var age15To24Percentage: Int?
    var age25To44Percentage: Int?
    var trainStationKm: Double?
    var supermarketKm: Double?
    var generalPractitionerKm: Double?
    var primarySchoolKm: Double?
    var daycareKm: Double?
    var dataYear: Int

    func apply(to model: Neighborhood) {
        model.code = code
        model.name = name
        model.municipality = municipality
        model.municipalityCode = municipalityCode
        model.latitude = latitude
        model.longitude = longitude
        model.population = population
        model.populationDensity = populationDensity
        model.averageHomeValue = averageHomeValue
        model.rentalHomesPercentage = rentalHomesPercentage
        model.ownerOccupiedPercentage = ownerOccupiedPercentage
        model.singlePersonHouseholdsPercentage = singlePersonHouseholdsPercentage
        model.age15To24Percentage = age15To24Percentage
        model.age25To44Percentage = age25To44Percentage
        model.trainStationKm = trainStationKm
        model.supermarketKm = supermarketKm
        model.generalPractitionerKm = generalPractitionerKm
        model.primarySchoolKm = primarySchoolKm
        model.daycareKm = daycareKm
        model.dataYear = dataYear
    }
}

/// Pure parsing of PDOK GeoJSON pages. No I/O, so it is fully unit-tested.
enum PDOKNeighborhoodParser {
    struct Page: Sendable {
        var records: [NeighborhoodRecord]
        var skipped: Int
        var next: URL?
    }

    /// CBS marks suppressed / not-applicable values with large negative sentinels (e.g. -99997).
    static func clean(_ value: Double?) -> Double? {
        guard let value, value >= 0, value.isFinite else { return nil }
        return value
    }

    static func parse(_ data: Data, fallbackYear: Int = 0) throws -> Page {
        let collection = try JSONDecoder().decode(FeatureCollection.self, from: data)
        var records: [NeighborhoodRecord] = []
        var skipped = 0

        for feature in collection.features {
            let p = feature.properties
            // Water-only areas ("JA"), the "Buitenland" placeholder ("B") and districts without
            // residents are irrelevant for people looking for a place to live.
            guard p.water?.uppercased() == "NEE" || p.water == nil,
                  let code = p.wijkcode?.trimmed, !code.isEmpty,
                  let name = p.wijknaam?.trimmed, !name.isEmpty,
                  let municipality = p.gemeentenaam?.trimmed, !municipality.isEmpty,
                  let municipalityCode = p.gemeentecode?.trimmed, !municipalityCode.isEmpty,
                  let population = whole(p.aantal_inwoners), population > 0,
                  let centroid = feature.geometry.flatMap(Geo.centroid(of:))
            else {
                skipped += 1
                continue
            }

            records.append(NeighborhoodRecord(
                code: code,
                name: name,
                municipality: municipality,
                municipalityCode: municipalityCode,
                latitude: centroid.lat,
                longitude: centroid.lon,
                population: population,
                populationDensity: whole(p.bevolkingsdichtheid_inwoners_per_km2),
                // Published in thousands of euros.
                averageHomeValue: whole(p.gemiddelde_woningwaarde).map { $0 * 1_000 },
                rentalHomesPercentage: percentage(p.percentage_huurwoningen),
                ownerOccupiedPercentage: percentage(p.percentage_koopwoningen),
                singlePersonHouseholdsPercentage: percentage(p.percentage_eenpersoonshuishoudens),
                age15To24Percentage: percentage(p.percentage_personen_15_tot_25_jaar),
                age25To44Percentage: percentage(p.percentage_personen_25_tot_45_jaar),
                trainStationKm: clean(p.treinstation_gemiddelde_afstand_in_km),
                supermarketKm: clean(p.grote_supermarkt_gemiddelde_afstand_in_km),
                generalPractitionerKm: clean(p.huisartsenpraktijk_gemiddelde_afstand_in_km),
                primarySchoolKm: clean(p.basisonderwijs_gemiddelde_afstand_in_km),
                daycareKm: clean(p.kinderdagverblijf_gemiddelde_afstand_in_km),
                dataYear: p.jaar ?? fallbackYear
            ))
        }

        let next = collection.links?
            .first { $0.rel == "next" }
            .flatMap { URL(string: $0.href) }
        return Page(records: records, skipped: skipped, next: next)
    }

    private static func percentage(_ value: Double?) -> Int? {
        whole(value).map { min($0, 100) }
    }

    /// Non-negative whole number, tolerating values serialised as floats.
    static func whole(_ value: Double?) -> Int? {
        clean(value).map { Int($0.rounded()) }
    }

    // MARK: GeoJSON shapes (only the fields we use; unknown keys are ignored)

    struct FeatureCollection: Decodable {
        var features: [Feature]
        var links: [Link]?
    }

    struct Link: Decodable {
        var rel: String
        var href: String
    }

    struct Feature: Decodable {
        var properties: Properties
        var geometry: GeoJSONGeometry?

        private enum CodingKeys: String, CodingKey { case properties, geometry }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            properties = try container.decode(Properties.self, forKey: .properties)
            // An unsupported or broken geometry skips this feature instead of failing the page.
            geometry = try? container.decodeIfPresent(GeoJSONGeometry.self, forKey: .geometry)
        }
    }

    // Property names mirror the PDOK schema verbatim.
    // swiftlint:disable identifier_name
    struct Properties: Decodable {
        var wijkcode: String?
        var wijknaam: String?
        var gemeentecode: String?
        var gemeentenaam: String?
        var water: String?
        var jaar: Int?
        var aantal_inwoners: Double?
        var bevolkingsdichtheid_inwoners_per_km2: Double?
        var gemiddelde_woningwaarde: Double?
        var percentage_huurwoningen: Double?
        var percentage_koopwoningen: Double?
        var percentage_eenpersoonshuishoudens: Double?
        var percentage_personen_15_tot_25_jaar: Double?
        var percentage_personen_25_tot_45_jaar: Double?
        var treinstation_gemiddelde_afstand_in_km: Double?
        var grote_supermarkt_gemiddelde_afstand_in_km: Double?
        var huisartsenpraktijk_gemiddelde_afstand_in_km: Double?
        var basisonderwijs_gemiddelde_afstand_in_km: Double?
        var kinderdagverblijf_gemiddelde_afstand_in_km: Double?
    }
    // swiftlint:enable identifier_name
}

/// Downloads every district page from PDOK and upserts it by CBS code.
struct NeighborhoodImporter {
    struct Summary: Sendable, CustomStringConvertible {
        var created = 0
        var updated = 0
        var skipped = 0
        var pruned = 0
        var pages = 0

        var description: String {
            "pages=\(pages) created=\(created) updated=\(updated) skipped=\(skipped) pruned=\(pruned)"
        }
    }

    static let allowedHost = "api.pdok.nl"

    let client: any Client
    let db: any Database
    let logger: Logger

    /// Features carry full district polygons (~170 KB each), so pages are kept small.
    static func firstPageURL(year: Int, pageSize: Int = 50) -> URL {
        URL(string: "https://\(allowedHost)/cbs/wijken-en-buurten-\(year)/ogc/v1/collections/wijken/items?f=json&limit=\(pageSize)")!
    }

    /// - Parameter prune: delete districts that are no longer in the dataset (e.g. after CBS
    ///   redraws boundaries). Moves that referenced them keep working; the link becomes NULL.
    func run(year: Int, prune: Bool, dryRun: Bool) async throws -> Summary {
        var summary = Summary()
        var existing = Dictionary(
            try await Neighborhood.query(on: db).all().map { ($0.code, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        var seen = Set<String>()
        var url: URL? = Self.firstPageURL(year: year)

        while let pageURL = url {
            // Follow only links on the expected host (never let a response redirect us elsewhere).
            guard pageURL.scheme == "https", pageURL.host == Self.allowedHost else {
                throw Abort(.badGateway, reason: "Refusing to follow pagination link to \(pageURL.host ?? "?").")
            }
            let response = try await client.get(URI(string: pageURL.absoluteString)) { req in
                req.headers.replaceOrAdd(name: .accept, value: "application/geo+json, application/json")
                req.headers.replaceOrAdd(name: .userAgent, value: "VerhuisVriend-importer/1.0")
            }
            guard response.status == .ok, let body = response.body else {
                throw Abort(.badGateway, reason: "PDOK answered \(response.status.code) for \(pageURL.absoluteString)")
            }
            let page = try PDOKNeighborhoodParser.parse(Data(body.readableBytesView), fallbackYear: year)
            summary.pages += 1
            summary.skipped += page.skipped

            // Build the write set outside the (Sendable) transaction closure.
            var changed: [Neighborhood] = []
            for record in page.records where seen.insert(record.code).inserted {
                if let model = existing[record.code] {
                    record.apply(to: model)
                    if model.hasChanges {
                        summary.updated += 1
                        changed.append(model)
                    }
                } else {
                    let model = Neighborhood()
                    record.apply(to: model)
                    existing[record.code] = model
                    summary.created += 1
                    changed.append(model)
                }
            }

            if !dryRun, !changed.isEmpty {
                let batch = changed
                try await db.transaction { tx in
                    for model in batch {
                        try await model.save(on: tx)
                    }
                }
            }

            if summary.pages % 10 == 0 {
                logger.info("Neighborhood import progress: \(summary)")
            }
            url = page.next
        }

        if prune, !dryRun, !seen.isEmpty {
            let stale = existing.keys.filter { !seen.contains($0) }
            if !stale.isEmpty {
                try await Neighborhood.query(on: db).filter(\.$code ~~ stale).delete()
                summary.pruned = stale.count
            }
        }
        return summary
    }
}

/// `swift run App import-neighborhoods [--year 2024] [--prune] [--dry-run]`
struct ImportNeighborhoodsCommand: AsyncCommand {
    struct Signature: CommandSignature {
        @Option(name: "year", help: "CBS reference year of the PDOK dataset (default 2024).")
        var year: Double?

        @Flag(name: "prune", help: "Delete districts that no longer exist in the dataset.")
        var prune: Bool

        @Flag(name: "dry-run", help: "Download and parse, but do not write to the database.")
        var dryRun: Bool
    }

    var help: String { "Imports Dutch districts and their statistics from CBS / PDOK (CC BY 4.0)." }

    func run(using context: CommandContext, signature: Signature) async throws {
        let app = context.application
        let year = signature.year ?? 2024
        guard (2015...2100).contains(year) else {
            throw Abort(.badRequest, reason: "--year must be between 2015 and 2100.")
        }
        context.console.info("Importing CBS districts \(year) from PDOK… (this downloads a few hundred MB)")
        let summary = try await NeighborhoodImporter(client: app.client, db: app.db, logger: app.logger)
            .run(year: year, prune: signature.prune, dryRun: signature.dryRun)
        context.console.success("Done: \(summary)\(signature.dryRun ? " (dry run)" : "")")
    }
}
