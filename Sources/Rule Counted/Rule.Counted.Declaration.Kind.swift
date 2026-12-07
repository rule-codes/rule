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
        /// A subscript of a value, or of the type when it is static.
        case instanceSubscript
        case staticSubscript
        /// An operator: declared in a type (static) or at the top level, called as `a + b`, `-a` or `a%`.
        case infixOperator
        case prefixOperator
        case postfixOperator
        /// A macro: it is expanded where it is used, so no call of it runs.
        case macro
    }
}
