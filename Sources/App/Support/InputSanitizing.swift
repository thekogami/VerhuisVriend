import Vapor

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Trims the string and rejects it if nothing is left or it exceeds `maxLength`.
    func requiredText(_ field: String, maxLength: Int) throws -> String {
        let value = trimmed
        guard !value.isEmpty else {
            throw Abort(.unprocessableEntity, reason: "\(field) must not be empty.")
        }
        guard value.count <= maxLength else {
            throw Abort(.unprocessableEntity, reason: "\(field) must be at most \(maxLength) characters.")
        }
        return value
    }
}

extension Optional where Wrapped == String {
    /// Trims the string; blank becomes `nil`. Rejects values longer than `maxLength`.
    func optionalText(_ field: String, maxLength: Int) throws -> String? {
        guard let value = self?.trimmed, !value.isEmpty else { return nil }
        guard value.count <= maxLength else {
            throw Abort(.unprocessableEntity, reason: "\(field) must be at most \(maxLength) characters.")
        }
        return value
    }
}

extension Array where Element == String {
    /// Trims entries, drops blanks and case-insensitive duplicates (keeping the first spelling),
    /// and bounds both the number of entries and their length.
    func sanitizedList(_ field: String, maxItems: Int = 30, maxLength: Int = 60) throws -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for raw in self {
            let value = raw.trimmed
            guard !value.isEmpty, seen.insert(value.lowercased()).inserted else { continue }
            guard value.count <= maxLength else {
                throw Abort(.unprocessableEntity, reason: "Each \(field) entry must be at most \(maxLength) characters.")
            }
            result.append(value)
        }
        guard result.count <= maxItems else {
            throw Abort(.unprocessableEntity, reason: "\(field) may contain at most \(maxItems) entries.")
        }
        return result
    }
}

extension Request {
    /// Reads a UUID path parameter, answering 400 (not 500) when it is malformed.
    func uuidParameter(_ name: String) throws -> UUID {
        guard let id = parameters.get(name, as: UUID.self) else {
            throw Abort(.badRequest, reason: "Invalid or missing identifier '\(name)'.")
        }
        return id
    }
}

enum BusinessIdentifiers {
    /// Normalises a Dutch Chamber of Commerce (KvK) number: strips spaces/dots, requires 8 digits.
    static func kvkNumber(_ raw: String?, field: String = "kvkNumber") throws -> String? {
        guard let raw else { return nil }
        let digits = raw.filter { !$0.isWhitespace && $0 != "." && $0 != "-" }
        if digits.isEmpty { return nil }
        guard digits.count == 8, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else {
            throw Abort(.unprocessableEntity, reason: "\(field) must be an 8-digit KvK number.")
        }
        return digits
    }

    /// Accepts only absolute http(s) URLs, so the client never renders `javascript:` links.
    static func website(_ raw: String?) -> String? {
        guard let value = raw?.trimmed, !value.isEmpty, value.count <= 255,
              let url = URL(string: value), let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http", url.host?.isEmpty == false
        else { return nil }
        return value
    }

    /// Minimal email sanity check for imported data (user input is validated by `Validations`).
    static func email(_ raw: String?) -> String? {
        guard let value = raw?.trimmed.lowercased(), value.count <= 254 else { return nil }
        let parts = value.split(separator: "@")
        guard parts.count == 2, !parts[0].isEmpty, parts[1].contains("."), !value.contains(" ") else { return nil }
        return value
    }
}

/// Escapes `%`, `_` and `\` so user input is matched literally inside a SQL `LIKE` pattern.
func likePattern(containing term: String) -> String {
    let escaped = term
        .replacingOccurrences(of: "\\", with: "\\\\")
        .replacingOccurrences(of: "%", with: "\\%")
        .replacingOccurrences(of: "_", with: "\\_")
    return "%\(escaped)%"
}
