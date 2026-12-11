extension Rule {
    public enum Kind: Swift.CaseIterable, Swift.Sendable {
        case atom
        case standard
        case composition
        case extensions
        case control
    }
}

extension Rule.Kind {
    public var name: Swift.String {
        switch self {
        case .atom: "atom"
        case .standard: "standard"
        case .composition: "composition"
        case .extensions: "extensions"
        case .control: "control"
        }
    }

    public init?(name: Swift.String) {
        guard let kind = Self.allCases.first(where: { $0.name == name }) else { return nil }
        self = kind
    }
}
