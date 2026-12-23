#if Command
    internal import Rule

    extension Rule.Required {
        enum Conformance {}
    }

    extension Rule.Required.Conformance {
        static let plain: Swift.Set<Swift.String> = [
            "CustomStringConvertible", "CustomDebugStringConvertible", "CustomReflectable", "Error", "LocalizedError", "Identifiable", "Sendable",
        ]

        static let coded: Swift.Set<Swift.String> = [
            "Codable", "Encodable", "Decodable", "Coder", "Coding", "Parser", "Parsing", "Serializer", "Serializing",
        ]

        static let shown: Swift.Set<Swift.String> = ["View", "Document", "Statement", "Drawing", "Stylesheet", "StyleSheet"]

        static let statements: Swift.Set<Swift.String> = ["Select", "Insert", "Update", "Delete"]
    }

    extension Rule.Required.Conformance {
        static func kind(of name: Swift.String) -> Rule.Required.Kind {
            let parts = name.split(separator: ".").map { $0.filter { $0 != "`" } }
            let last = parts.last ?? ""
            if last.hasPrefix("ExpressibleBy") || plain.contains(last) { return .example }
            if isRendered(name) { return .snapshot }
            if last == "RawRepresentable" || last == "LosslessStringConvertible" || parts.contains(where: coded.contains) { return .trip }
            return .law
        }

        static func isRendered(_ name: Swift.String) -> Swift.Bool {
            shown.contains(name.split(separator: ".").last.map { $0.filter { $0 != "`" } } ?? "")
        }

        static func isStatement(_ declaration: Swift.String) -> Swift.Bool {
            guard let start = Rule.Required.Suite.arrow(in: declaration) ?? declaration.firstRange(of: ": ")?.upperBound else { return false }
            let type = declaration[start...].drop { $0 == " " }.prefix { $0.isLetter || $0 == "." }
            let parts = type.split(separator: ".")
            guard parts.first == "SQL", parts.count == 2, let last = parts.last else { return false }
            return statements.contains(Swift.String(last.hasSuffix("Of") ? last.dropLast(2) : last))
        }
    }
#endif
