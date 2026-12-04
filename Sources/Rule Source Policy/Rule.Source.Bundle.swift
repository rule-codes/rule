public import Rule_Model

extension Rule.Source {
    public enum Bundle: Swift.String, CaseIterable, Sendable {
        case primitives
        case standards
        case rule
        case product
    }
}

extension Rule.Source.Bundle {
    public var token: Swift.String { rawValue }
}
