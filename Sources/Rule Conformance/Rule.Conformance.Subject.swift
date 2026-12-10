public import Rule

extension Rule.Conformance {
    public struct Subject: Sendable, Hashable {
        public enum Kind: Sendable, Hashable {
            case `struct`
            case `enum`
        }

        public let name: Swift.String
        public let kind: Kind
        public let file: Swift.String
        public let frozen: Swift.Bool
        public let parameters: [Swift.String]?
        public let inhabited: Swift.Bool
        public let condition: Swift.String?
        public var declared: Swift.Set<Swift.String>
        public var sendableWritten: Swift.Bool

        public init(
            name: Swift.String,
            kind: Kind,
            file: Swift.String,
            frozen: Swift.Bool = false,
            parameters: [Swift.String]? = [],
            inhabited: Swift.Bool = true,
            condition: Swift.String? = nil,
            declared: Swift.Set<Swift.String> = [],
            sendableWritten: Swift.Bool = false
        ) {
            self.name = name
            self.kind = kind
            self.file = file
            self.frozen = frozen
            self.parameters = parameters
            self.inhabited = inhabited
            self.condition = condition
            self.declared = declared
            self.sendableWritten = sendableWritten
        }
    }
}

extension Rule.Conformance.Subject {
    public var key: Swift.String { Rule.Conformance.key(name) }

    public var simple: Swift.String {
        Swift.String(key.split(separator: ".").last ?? "")
    }

    public func declares(_ conformance: Rule.Conformance.Name) -> Swift.Bool {
        !declared.isDisjoint(with: conformance.declaring)
    }
}

extension Rule.Conformance {
    public static func key(_ written: Swift.String) -> Swift.String {
        var text = written.filter { $0 != "`" && !$0.isWhitespace }
        while let range = text.firstRange(of: "::") {
            let start = text[..<range.lowerBound].lastIndex { !($0.isLetter || $0.isNumber || $0 == "_") }
            let from = start.map { text.index(after: $0) } ?? text.startIndex
            text.removeSubrange(from..<range.upperBound)
        }
        while text.hasPrefix("Swift.") { text.removeFirst(6) }
        return text
    }
}
