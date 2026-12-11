public import Rule

extension Rule.Source {
    public enum Bundle: Swift.String, CaseIterable, Sendable {
        case rule
        case product
    }
}

extension Rule.Source.Bundle {
    public var token: Swift.String { rawValue }
}
