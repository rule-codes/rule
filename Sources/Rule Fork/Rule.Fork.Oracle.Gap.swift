public import JSON
public import Rule

extension Rule.Fork.Oracle {
    public struct Gap: Swift.Sendable, Swift.Hashable {
        public var kind: Kind
        public var file: Swift.String
        public var line: Swift.Int
        public var column: Swift.Int
        public var symbol: Swift.String
        public var message: Swift.String
        public var round: Swift.Int

        public init(
            kind: Kind,
            file: Swift.String = "",
            line: Swift.Int = 0,
            column: Swift.Int = 0,
            symbol: Swift.String = "",
            message: Swift.String,
            round: Swift.Int = 0
        ) {
            self.kind = kind
            self.file = file
            self.line = line
            self.column = column
            self.symbol = symbol
            self.message = message
            self.round = round
        }
    }
}

extension Rule.Fork.Oracle.Gap {
    public func json(of subject: Rule.Fork.Oracle.Subject, in review: Rule.Fork.Review<Self> = .init()) -> JSON {
        .object([
            ("repository", .string(subject.repository)),
            ("revision", .string(subject.revision)),
            ("upstream", .string(subject.upstream)),
            ("matches", .string(subject.matches)),
            ("kind", .string(kind.rawValue)),
            ("file", .string(file)),
            ("line", .number(line)),
            ("column", .number(column)),
            ("symbol", .string(symbol)),
            ("message", .string(message)),
            ("round", .number(round)),
            ("listed", .bool(review.accepted.contains(self))),
        ])
    }
}
