extension Rule {
    public struct Case: Hashable, Sendable {
        public let name: String
        public let citations: [String]?
        public let text: String

        public init(_ name: String, citing citations: [String]? = nil, _ text: String) {
            self.name = name
            self.citations = citations
            self.text = text
        }
    }
}

extension Rule.Case {
    public func text(_ values: [String: String]) -> String {
        var filled = ""
        var rest = text[...]
        while let open = rest.firstIndex(of: "‹") {
            let inside = rest[open...].dropFirst()
            guard let close = inside.firstIndex(of: "›") else { break }
            let gap = String(inside[..<close])
            filled += rest[..<open] + (values[gap] ?? "‹\(gap)›")
            rest = inside[close...].dropFirst()
        }
        return filled + rest
    }
}
