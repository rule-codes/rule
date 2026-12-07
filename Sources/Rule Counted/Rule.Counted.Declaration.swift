public import Rule

extension Rule.Counted {
    /// A public declaration a counted call can be written for, read from a library target's source.
    public struct Declaration: Sendable, Hashable {
        public let kind: Kind
        /// The type it is declared in, as the source spells it (`NIST.FIPS.SHA256`), or nil at the top level.
        public let owner: Swift.String?
        public let name: Swift.String
        public let parameters: [Parameter]
        /// The type of its result as written, with `Self` spelled as the owner; nil for none.
        public let result: Swift.String?
        /// Whether the owner is a class declared in the same source, so an initializer makes one instance.
        public let isOfClass: Swift.Bool
        /// Whether it throws, so a call is written `try?`, and whether it is a failable initializer; neither
        /// makes a value to build other calls from.
        public let throwing: Swift.Bool
        public let failable: Swift.Bool
        /// Whether it is a stored property, whose read is not worth a count but is a value to build calls from.
        public let stored: Swift.Bool
        /// Its own generic parameters, in order.
        public let generics: [Swift.String]
        /// What it and the types and extensions around it require of generic parameters, the owner's included.
        public let requirements: [Requirement]
        /// Why no call can be written for it, when one cannot: it is async, variadic, takes an opaque value.
        public let refusal: Swift.String?
        /// Whether it is a `mutating` or `consuming` member, so it is called on a variable copy of the value made
        /// outside the count.
        public let isMutating: Swift.Bool
        /// The platform condition it is declared under, as the compiler reads it (`(canImport(SwiftUI))`), or nil
        /// when it is declared for every platform: the conditions of the `#if` clauses around it that name only
        /// the platform, each earlier clause of the same `#if` negated.
        public var condition: Swift.String?

        public init(
            kind: Kind,
            owner: Swift.String?,
            name: Swift.String,
            parameters: [Parameter],
            result: Swift.String?,
            isOfClass: Swift.Bool = false,
            stored: Swift.Bool = false,
            throwing: Swift.Bool = false,
            failable: Swift.Bool = false,
            generics: [Swift.String] = [],
            requirements: [Requirement] = [],
            refusal: Swift.String? = nil,
            isMutating: Swift.Bool = false
        ) {
            self.kind = kind
            self.owner = owner
            self.name = name
            self.parameters = parameters
            self.result = result
            self.isOfClass = isOfClass
            self.stored = stored
            self.throwing = throwing
            self.failable = failable
            self.generics = generics
            self.requirements = requirements
            self.refusal = refusal
            self.isMutating = isMutating
        }
    }
}

extension Rule.Counted.Declaration {
    /// Whether the `#if` condition `condition` names only the platform: it is made of `os`, `canImport`, `arch`
    /// and `targetEnvironment` tests joined by `!`, `&&`, `||` and parentheses, so it reads the same in every
    /// target of one build. A condition that names a flag, a feature or the compiler does not.
    public static func isPlatform(_ condition: Swift.String) -> Swift.Bool {
        var rest = Swift.Substring(condition)
        var tests = 0
        while let character = rest.first {
            if character.isWhitespace || "!&|()".contains(character) {
                rest = rest.dropFirst()
                continue
            }
            guard let test = ["os(", "canImport(", "arch(", "targetEnvironment("].first(where: rest.hasPrefix) else { return false }
            rest = rest.dropFirst(test.count)
            guard let close = rest.firstIndex(of: ")"), rest[..<close].allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" }) else {
                return false
            }
            rest = rest[rest.index(after: close)...]
            tests += 1
        }
        return tests > 0
    }

    /// The declaration as `Owner.name(label:)`.
    public var spelled: Swift.String {
        let base = owner.map { "\($0)." } ?? ""
        switch kind {
        case .staticProperty, .instanceProperty:
            return base + name

        case .enumCase:
            guard !parameters.isEmpty else { return base + name }
            return base + name + "(" + parameters.map { "\($0.label ?? "_"):" }.joined() + ")"

        case .initializer, .staticFunction, .instanceFunction, .freeFunction:
            let labels = parameters.map { "\($0.label ?? "_"):" }.joined()
            return base + "\(kind == .initializer ? "init" : name)(\(labels))"

        case .instanceSubscript, .staticSubscript:
            return base + "subscript(" + parameters.map { "\($0.label ?? "_"):" }.joined() + ")"

        case .infixOperator, .prefixOperator, .postfixOperator:
            let fixity = kind == .prefixOperator ? "prefix " : kind == .postfixOperator ? "postfix " : ""
            return base + fixity + name + "(" + parameters.map { _ in "_:" }.joined() + ")"
        }
    }
}
