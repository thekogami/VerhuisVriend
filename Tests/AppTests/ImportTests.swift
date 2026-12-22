@testable import App
import Foundation
import Testing

/// Parsers for the official data sources. Fixtures mirror the real response shapes
/// (PDOK OGC API GeoJSON and `osmium export` / Overpass JSON), trimmed to a few features.
@Suite("Data imports")
struct ImportTests {
    // MARK: PDOK / CBS districts

    static let pdokPage = """
    {
      "type": "FeatureCollection",
      "links": [
        {"rel": "self", "href": "https://api.pdok.nl/cbs/wijken-en-buurten-2024/ogc/v1/collections/wijken/items?f=json&limit=3"},
        {"rel": "next", "href": "https://api.pdok.nl/cbs/wijken-en-buurten-2024/ogc/v1/collections/wijken/items?cursor=A-Q%7CnLPiYw&f=json&limit=3"}
      ],
      "numberReturned": 3,
      "features": [
        {
          "type": "Feature", "id": "5337b4a4-676c-5e4d-b9c5-aa2afa4c67c1",
          "properties": {
            "wijkcode": "WK0363AA", "wijknaam": "Haarlemmerbuurt", "gemeentecode": "GM0363",
            "gemeentenaam": "Amsterdam", "water": "NEE", "jaar": 2024,
            "aantal_inwoners": 9180, "bevolkingsdichtheid_inwoners_per_km2": 16948,
            "gemiddelde_woningwaarde": 610, "percentage_huurwoningen": 70, "percentage_koopwoningen": 29,
            "percentage_eenpersoonshuishoudens": 61, "percentage_personen_15_tot_25_jaar": 10,
            "percentage_personen_25_tot_45_jaar": 34, "treinstation_gemiddelde_afstand_in_km": 1.6,
            "grote_supermarkt_gemiddelde_afstand_in_km": 0.4, "huisartsenpraktijk_gemiddelde_afstand_in_km": 0.5,
            "basisonderwijs_gemiddelde_afstand_in_km": 0.6, "kinderdagverblijf_gemiddelde_afstand_in_km": 0.3,
            "gemiddeld_inkomen_per_inwoner": -99997, "aantal_studenten_wo": 350
          },
          "geometry": {"type": "MultiPolygon", "coordinates": [[[[4.88, 52.38], [4.89, 52.38], [4.89, 52.39], [4.88, 52.39], [4.88, 52.38]]]]}
        },
        {
          "type": "Feature", "id": "4f42d704-840a-5d46-b659-ca678fc2abe8",
          "properties": {
            "wijkcode": "WK036399", "wijknaam": "Groot water", "gemeentecode": "GM0363",
            "gemeentenaam": "Amsterdam", "water": "JA", "jaar": 2024, "aantal_inwoners": -99997
          },
          "geometry": {"type": "MultiPolygon", "coordinates": [[[[4.9, 52.4], [4.95, 52.4], [4.95, 52.45], [4.9, 52.4]]]]}
        },
        {
          "type": "Feature", "id": "9a0c0000-0000-0000-0000-000000000000",
          "properties": {
            "wijkcode": "WK0344AB", "wijknaam": "Lombok", "gemeentecode": "GM0344", "gemeentenaam": "Utrecht",
            "water": "NEE", "jaar": 2024, "aantal_inwoners": 5100.0, "gemiddelde_woningwaarde": -99997,
            "percentage_huurwoningen": 55
          },
          "geometry": {"type": "Polygon", "coordinates": [[[5.09, 52.08], [5.11, 52.08], [5.11, 52.10], [5.09, 52.10], [5.09, 52.08]]]}
        }
      ]
    }
    """

    @Test("PDOK page: real districts are parsed, water areas skipped, sentinels become nil")
    func parsePDOKPage() throws {
        let page = try PDOKNeighborhoodParser.parse(Data(Self.pdokPage.utf8))
        #expect(page.records.count == 2)
        #expect(page.skipped == 1)
        #expect(page.next?.host == "api.pdok.nl")

        let haarlemmerbuurt = try #require(page.records.first)
        #expect(haarlemmerbuurt.code == "WK0363AA")
        #expect(haarlemmerbuurt.municipality == "Amsterdam")
        #expect(haarlemmerbuurt.population == 9_180)
        #expect(haarlemmerbuurt.averageHomeValue == 610_000) // published in thousands of euros
        #expect(haarlemmerbuurt.rentalHomesPercentage == 70)
        #expect(haarlemmerbuurt.trainStationKm == 1.6)
        #expect(haarlemmerbuurt.dataYear == 2024)
        #expect(abs(haarlemmerbuurt.latitude - 52.385) < 0.0001)
        #expect(abs(haarlemmerbuurt.longitude - 4.885) < 0.0001)

        let lombok = page.records[1]
        #expect(lombok.population == 5_100) // tolerates numbers serialised as floats
        #expect(lombok.averageHomeValue == nil)
        #expect(lombok.supermarketKm == nil)
    }

    @Test("Last PDOK page has no next link")
    func parseLastPage() throws {
        let page = try PDOKNeighborhoodParser.parse(Data(#"{"type":"FeatureCollection","features":[],"links":[]}"#.utf8))
        #expect(page.records.isEmpty)
        #expect(page.next == nil)
    }

    @Test("Polygon centroid is area-weighted, not a vertex average")
    func centroid() throws {
        // An L-shaped polygon: the vertex average and the true centroid differ.
        let geometry = GeoJSONGeometry.polygon([[[0, 0], [2, 0], [2, 1], [1, 1], [1, 2], [0, 2], [0, 0]]])
        let c = try #require(Geo.centroid(of: geometry))
        #expect(abs(c.lon - 5.0 / 6.0) < 1e-9)
        #expect(abs(c.lat - 5.0 / 6.0) < 1e-9)
    }

    // MARK: OpenStreetMap companies

    static let osmiumExport = """
    {
      "type": "FeatureCollection",
      "features": [
        {
          "type": "Feature",
          "geometry": {"type": "Point", "coordinates": [5.1214, 52.0907]},
          "properties": {
            "@type": "node", "@id": 1234567, "office": "moving_company", "name": "Verhuisbedrijf Domstad",
            "phone": "+31 30 123 4567;+31 6 12345678", "website": "https://example.nl",
            "addr:street": "Oudegracht", "addr:housenumber": "1", "addr:postcode": "3511 aa", "addr:city": "Utrecht",
            "ref:kvk": "1234 5678"
          }
        },
        {
          "type": "Feature",
          "geometry": {"type": "Polygon", "coordinates": [[[4.0, 52.0], [4.002, 52.0], [4.002, 52.002], [4.0, 52.002], [4.0, 52.0]]]},
          "properties": {"@type": "way", "@id": 42, "office": "moving_company", "name": "Westland Movers",
                         "contact:website": "javascript:alert(1)", "email": "INFO@westland.example"}
        },
        {
          "type": "Feature",
          "geometry": {"type": "Point", "coordinates": [5.0, 52.0]},
          "properties": {"@type": "node", "@id": 99, "office": "moving_company"}
        },
        {
          "type": "Feature",
          "geometry": {"type": "Point", "coordinates": [5.0, 52.0]},
          "properties": {"@type": "node", "@id": 100, "shop": "furniture", "name": "Not a mover"}
        }
      ]
    }
    """

    @Test("osmium GeoJSON: tags are mapped, unsafe URLs dropped, unnamed/non-movers skipped")
    func parseOsmiumExport() throws {
        let result = try OSMCompanyParser.parse(Data(Self.osmiumExport.utf8))
        #expect(result.records.count == 2)
        #expect(result.skipped == 2)

        let domstad = try #require(result.records.first)
        #expect(domstad.osmRef == "node/1234567")
        #expect(domstad.phone == "+31 30 123 4567")
        #expect(domstad.address == "Oudegracht 1")
        #expect(domstad.postcode == "3511 AA")
        #expect(domstad.kvkNumber == "12345678")
        #expect(domstad.website == "https://example.nl")
        #expect(domstad.latitude == 52.0907)

        let westland = result.records[1]
        #expect(westland.osmRef == "way/42")
        #expect(westland.website == nil) // never store javascript: links
        #expect(westland.email == "info@westland.example")
        #expect(westland.latitude.map { abs($0 - 52.001) < 0.0001 } == true)
    }

    @Test("Overpass JSON with `out center` is accepted too")
    func parseOverpass() throws {
        let json = """
        {"elements": [
          {"type": "node", "id": 7, "lat": 51.92, "lon": 4.48, "tags": {"office": "moving_company", "name": "Maas Verhuizingen"}},
          {"type": "way", "id": 8, "center": {"lat": 51.5, "lon": 5.4}, "tags": {"office": "moving_company", "name": "Brabant Moves"}},
          {"type": "node", "id": 7, "lat": 51.92, "lon": 4.48, "tags": {"office": "moving_company", "name": "Maas Verhuizingen"}}
        ]}
        """
        let result = try OSMCompanyParser.parse(Data(json.utf8))
        #expect(result.records.map(\.osmRef) == ["node/7", "way/8"])
        #expect(result.records[1].latitude == 51.5)
    }

    @Test("Unknown export formats are rejected")
    func rejectUnknownFormat() {
        #expect(throws: (any Error).self) {
            try OSMCompanyParser.parse(Data(#"{"foo": []}"#.utf8))
        }
    }

    // MARK: Identifiers

    @Test("KvK numbers are normalised to 8 digits", arguments: [
        ("12345678", "12345678"),
        ("1234 5678", "12345678"),
        ("12.34.56.78", "12345678"),
    ])
    func kvkNormalisation(raw: String, expected: String) throws {
        #expect(try BusinessIdentifiers.kvkNumber(raw) == expected)
    }

    @Test("Malformed KvK numbers are rejected", arguments: ["1234567", "123456789", "1234567a"])
    func kvkRejection(raw: String) {
        #expect(throws: (any Error).self) {
            try BusinessIdentifiers.kvkNumber(raw)
        }
    }

    @Test("Only http(s) websites are accepted")
    func websiteSanitising() {
        #expect(BusinessIdentifiers.website("https://verhuizen.nl") == "https://verhuizen.nl")
        #expect(BusinessIdentifiers.website("javascript:alert(1)") == nil)
        #expect(BusinessIdentifiers.website("ftp://files.example") == nil)
        #expect(BusinessIdentifiers.website("not a url") == nil)
    }
}
