public import Rule

extension Rule.Counted {
    public struct Declaration: Sendable, Hashable {
        public let kind: Kind
        public let owner: Swift.String?
        public let name: Swift.String
        public let parameters: [Parameter]
        public let result: Swift.String?
        public let isOfClass: Swift.Bool
        public let throwing: Swift.Bool
        public let failable: Swift.Bool
        public let stored: Swift.Bool
        public let generics: [Swift.String]
        public let requirements: [Requirement]
        public let refusal: Swift.String?
        public let isMutating: Swift.Bool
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
    public static func isPlatform(_ condition: Swift.String) -> Swift.Bool {
        isPlatform(condition, literals: false)
    }

    static func isPlatform(_ condition: Swift.String, literals: Swift.Bool) -> Swift.Bool {
        var rest = Swift.Substring(condition)
        var tests = 0
        while let character = rest.first {
            if character.isWhitespace || "!&|()".contains(character) {
                rest = rest.dropFirst()
                continue
            }
            if literals, let literal = ["true", "false"].first(where: rest.hasPrefix),
                !(rest.dropFirst(literal.count).first.map { $0.isLetter || $0.isNumber || $0 == "_" } ?? false)
            {
                rest = rest.dropFirst(literal.count)
                tests += 1
                continue
            }
            guard let test = ["os(", "canImport(", "arch(", "targetEnvironment(", "hasFeature("].first(where: rest.hasPrefix) else { return false }
            rest = rest.dropFirst(test.count)
            guard let close = rest.firstIndex(of: ")"), rest[..<close].allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" }) else {
                return false
            }
            if test == "hasFeature(", rest[..<close] == "Embedded" { return false }
            rest = rest[rest.index(after: close)...]
            tests += 1
        }
        return tests > 0
    }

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
