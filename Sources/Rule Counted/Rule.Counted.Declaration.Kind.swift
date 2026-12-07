public import Rule_Model

extension Rule.Counted.Declaration {
    public enum Kind: Sendable, Hashable {
        case initializer
        case staticFunction
        case staticProperty
        case instanceFunction
        case instanceProperty
        case enumCase
        case freeFunction
    }
}
