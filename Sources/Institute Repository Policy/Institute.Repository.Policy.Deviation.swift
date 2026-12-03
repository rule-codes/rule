public import Institute_Model

extension Institute.Repository.Policy {
    public struct Deviation: Swift.Sendable, Swift.Equatable {
        public let platforms: Swift.String
        public let embeddedTarget: Swift.String
        /// `timeout-minutes:` as written; empty when absent. Validated by
        /// `Institute.CI.Timeout` when the plan reads it.
        public let timeout: Swift.String
        /// `layer:` as written; empty when absent. A repository in rule-codes states its layer here; one in another
        /// Institute organization may, and the stated layer comes before its organization's.
        public let layer: Swift.String
        /// `class:` as written; empty when absent. A product states `class: product`.
        public let kind: Swift.String

        public init(
            platforms: Swift.String = "",
            embeddedTarget: Swift.String = "",
            timeout: Swift.String = "",
            layer: Swift.String = "",
            kind: Swift.String = ""
        ) {
            self.platforms = platforms
            self.embeddedTarget = embeddedTarget
            self.timeout = timeout
            self.layer = layer
            self.kind = kind
        }
    }
}

extension Institute.Repository.Policy.Deviation {
    public static let path = ".github/metadata.yaml"

    public init(metadata text: Swift.String) {
        var values: [Swift.String: Swift.String] = [:]
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            guard let first = line.first, first != " ", first != "#",
                let colon = line.firstIndex(of: ":")
            else { continue }
            let key = Swift.String(line[..<colon])
            var value = line[line.index(after: colon)...].trimmingPrefix(" ")
            if let hash = value.indices.first(where: { value[$0] == "#" && $0 > value.startIndex && value[value.index(before: $0)] == " " }) {
                value = value[..<hash]
            }
            while value.last == " " { value = value.dropLast() }
            if value.count >= 2, let quote = value.first, quote == "\"" || quote == "'", value.last == quote {
                value = value.dropFirst().dropLast()
            }
            values[key] = Swift.String(value)
        }
        self.init(
            platforms: values["platforms"] ?? "",
            embeddedTarget: values["embedded-target"] ?? "",
            timeout: values["timeout-minutes"] ?? "",
            layer: values["layer"] ?? "",
            kind: values["class"] ?? ""
        )
    }
}
