public import Rule

extension Rule.Conformance.Subject {
    public enum Kind: Sendable, Hashable {
        case `struct`
        case `enum`
    }
}
