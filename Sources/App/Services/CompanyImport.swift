import Fluent
import Vapor

/// A moving company parsed from an OpenStreetMap export (`office=moving_company`).
struct CompanyRecord: Equatable, Sendable {
    var osmRef: String
    var name: String
    var phone: String?
    var email: String?
    var website: String?
    var address: String?
    var postcode: String?
    var city: String?
    var kvkNumber: String?
    var latitude: Double?
    var longitude: Double?

    /// Imports never overwrite a listing that a verified representative manages.
    func apply(to model: Company) {
        model.osmRef = osmRef
        model.name = name
        model.phone = phone
        model.email = email
        model.website = website
        model.address = address
        model.postcode = postcode
        model.city = city
        model.kvkNumber = kvkNumber ?? model.kvkNumber
        model.latitude = latitude
        model.longitude = longitude
        if let city, !model.serviceAreas.contains(where: { $0.caseInsensitiveCompare(city) == .orderedSame }) {
            model.serviceAreas = [city] + model.serviceAreas
        }
    }
}

/// Parses OpenStreetMap exports. Two formats are accepted:
/// - GeoJSON from `osmium export -a type,id` (properties `@type`, `@id` plus tags), the
///   recommended pipeline because it works from a Geofabrik extract;
/// - Overpass API JSON (`elements` with `tags` and `lat/lon` or `center`).
enum OSMCompanyParser {
    struct Result: Sendable {
        var records: [CompanyRecord]
        var skipped: Int
    }

    static func parse(_ data: Data) throws -> Result {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw Abort(.badRequest, reason: "Expected a JSON object (GeoJSON FeatureCollection or Overpass result).")
        }
        if let features = root["features"] as? [[String: Any]] {
            return parseGeoJSON(features)
        }
        if let elements = root["elements"] as? [[String: Any]] {
            return parseOverpass(elements)
        }
        throw Abort(.badRequest, reason: "Unrecognised OSM export: no 'features' or 'elements' array.")
    }

    private static func parseGeoJSON(_ features: [[String: Any]]) -> Result {
        var records: [CompanyRecord] = []
        var skipped = 0
        for feature in features {
            let properties = feature["properties"] as? [String: Any] ?? [:]
            var tags = properties.compactMapValues { $0 as? String }
            let type = tags.removeValue(forKey: "@type")
            let id = integerString(properties["@id"]) ?? tags["@id"]
            tags.removeValue(forKey: "@id")

            var centroid: (lat: Double, lon: Double)?
            if let geometry = feature["geometry"],
               let geometryData = try? JSONSerialization.data(withJSONObject: geometry),
               let decoded = try? JSONDecoder().decode(GeoJSONGeometry.self, from: geometryData) {
                centroid = Geo.centroid(of: decoded)
            }
            guard let type, let id, let record = record(type: type, id: id, tags: tags, centroid: centroid) else {
                skipped += 1
                continue
            }
            records.append(record)
        }
        return Result(records: dedupe(records), skipped: skipped)
    }

    private static func parseOverpass(_ elements: [[String: Any]]) -> Result {
        var records: [CompanyRecord] = []
        var skipped = 0
        for element in elements {
            let tags = (element["tags"] as? [String: Any] ?? [:]).compactMapValues { $0 as? String }
            let center = element["center"] as? [String: Any]
            let lat = number(element["lat"]) ?? number(center?["lat"])
            let lon = number(element["lon"]) ?? number(center?["lon"])
            let centroid = lat.flatMap { lat in lon.map { (lat: lat, lon: $0) } }
            guard let type = element["type"] as? String,
                  let id = integerString(element["id"]),
                  let record = record(type: type, id: id, tags: tags, centroid: centroid)
            else {
                skipped += 1
                continue
            }
            records.append(record)
        }
        return Result(records: dedupe(records), skipped: skipped)
    }

    /// Maps OSM tags to a record. Only operating moving companies with a name are kept.
    static func record(type: String, id: String, tags: [String: String],
                       centroid: (lat: Double, lon: Double)?) -> CompanyRecord? {
        let osmType: String
        switch type.lowercased() {
        case "n", "node": osmType = "node"
        case "w", "way": osmType = "way"
        case "r", "relation": osmType = "relation"
        default: return nil
        }
        guard tags["office"] == "moving_company",
              tags["disused:office"] == nil, tags["abandoned"] == nil,
              let name = tags["name"]?.trimmed, !name.isEmpty, name.count <= 120,
              id.allSatisfy(\.isNumber)
        else { return nil }

        func first(_ keys: String...) -> String? {
            keys.lazy.compactMap { tags[$0]?.trimmed }.first { !$0.isEmpty }
        }
        func limited(_ value: String?, _ max: Int) -> String? {
            guard let value, value.count <= max else { return nil }
            return value
        }

        let street = [first("addr:street"), first("addr:housenumber")].compactMap { $0 }.joined(separator: " ")
        // Some objects carry several values separated by ';' — keep the first.
        let phone = first("phone", "contact:phone")?.split(separator: ";").first.map { String($0).trimmed }
        let email = first("email", "contact:email")?.split(separator: ";").first.map { String($0).trimmed }

        return CompanyRecord(
            osmRef: "\(osmType)/\(id)",
            name: name,
            phone: limited(phone, 32),
            email: BusinessIdentifiers.email(email),
            website: BusinessIdentifiers.website(first("website", "contact:website", "url")),
            address: limited(street.isEmpty ? nil : street, 255),
            postcode: limited(first("addr:postcode")?.uppercased(), 10),
            city: limited(first("addr:city"), 100),
            kvkNumber: try? BusinessIdentifiers.kvkNumber(first("ref:kvk", "kvk")),
            latitude: centroid?.lat,
            longitude: centroid?.lon
        )
    }

    /// JSONSerialization yields Int/Double on Linux and NSNumber on Darwin; accept all.
    private static func number(_ value: Any?) -> Double? {
        switch value {
        case let v as Double: return v
        case let v as Int: return Double(v)
        case let v as Int64: return Double(v)
        case let v as NSNumber: return v.doubleValue
        case let v as String: return Double(v)
        default: return nil
        }
    }

    private static func integerString(_ value: Any?) -> String? {
        switch value {
        case let v as Int: return String(v)
        case let v as Int64: return String(v)
        case let v as NSNumber: return v.int64Value.description
        case let v as String where !v.isEmpty && v.allSatisfy(\.isNumber): return v
        default: return nil
        }
    }

    private static func dedupe(_ records: [CompanyRecord]) -> [CompanyRecord] {
        var seen = Set<String>()
        return records.filter { seen.insert($0.osmRef).inserted }
    }
}

struct CompanyImporter {
    struct Summary: Sendable, CustomStringConvertible {
        var created = 0
        var updated = 0
        var unchanged = 0
        var protected = 0
        var skipped = 0

        var description: String {
            "created=\(created) updated=\(updated) unchanged=\(unchanged) managedByOwner=\(protected) skipped=\(skipped)"
        }
    }

    let db: any Database

    func run(_ result: OSMCompanyParser.Result, dryRun: Bool) async throws -> Summary {
        var summary = Summary(skipped: result.skipped)
        let refs = result.records.map(\.osmRef)
        let existing = Dictionary(
            try await Company.query(on: db).filter(\.$osmRef ~~ refs).all().compactMap { company in
                company.osmRef.map { ($0, company) }
            },
            uniquingKeysWith: { first, _ in first }
        )

        var changed: [Company] = []
        for record in result.records {
            if let company = existing[record.osmRef] {
                // A verified representative owns the listing; keep their edits.
                if company.$owner.id != nil {
                    summary.protected += 1
                    continue
                }
                record.apply(to: company)
                if company.hasChanges {
                    summary.updated += 1
                    changed.append(company)
                } else {
                    summary.unchanged += 1
                }
            } else {
                // OSM data is public and real, but unverified: listed as approved with the
                // "unverified" label until a representative claims it.
                let company = Company(name: record.name, status: .approved, source: .openStreetMap)
                record.apply(to: company)
                summary.created += 1
                changed.append(company)
            }
        }

        if !dryRun, !changed.isEmpty {
            let batch = changed
            try await db.transaction { tx in
                for company in batch {
                    try await company.save(on: tx)
                }
            }
        }
        return summary
    }
}

/// `swift run App import-companies --file movers.geojson [--dry-run]`
///
/// The public Overpass API may not be used as a backend for commercial sites, so the import reads
/// a file produced offline from a Geofabrik extract (see `scripts/export-osm-movers.sh`).
struct ImportCompaniesCommand: AsyncCommand {
    struct Signature: CommandSignature {
        @Option(name: "file", short: "f", help: "Path to an osmium GeoJSON or Overpass JSON export.")
        var file: String?

        @Flag(name: "dry-run", help: "Parse and report, but do not write to the database.")
        var dryRun: Bool
    }

    var help: String { "Imports moving companies (office=moving_company) from an OpenStreetMap export (ODbL)." }

    func run(using context: CommandContext, signature: Signature) async throws {
        guard let path = signature.file, !path.isEmpty else {
            throw Abort(.badRequest, reason: "--file is required.")
        }
        let url = URL(fileURLWithPath: path)
        let data = try Data(contentsOf: url)
        let parsed = try OSMCompanyParser.parse(data)
        context.console.info("Parsed \(parsed.records.count) companies (\(parsed.skipped) skipped) from \(url.lastPathComponent).")

        let summary = try await CompanyImporter(db: context.application.db).run(parsed, dryRun: signature.dryRun)
        context.console.success("Done: \(summary)\(signature.dryRun ? " (dry run)" : "")")
    }
}
