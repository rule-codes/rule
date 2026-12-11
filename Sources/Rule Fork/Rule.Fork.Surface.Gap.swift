public import JSON
public import Rule

extension Rule.Fork.Surface {
    public struct Gap: Swift.Sendable, Swift.Hashable {
        public var kind: Kind
        public var module: Swift.String
        public var symbol: Swift.String
        public var upstream: Swift.String
        public var fork: Swift.String
        public var message: Swift.String
        public var group: Swift.String

        public init(
            kind: Kind,
            module: Swift.String,
            symbol: Swift.String,
            upstream: Swift.String = "",
            fork: Swift.String = "",
            message: Swift.String,
            group: Swift.String = ""
        ) {
            self.kind = kind
            self.module = module
            self.symbol = symbol
            self.upstream = upstream
            self.fork = fork
            self.message = message
            self.group = group
        }
    }
}

extension Rule.Fork.Surface.Gap {
    public func json(of subject: Rule.Fork.Oracle.Subject, in review: Rule.Fork.Review<Self> = .init()) -> JSON {
        .object([
            ("repository", .string(subject.repository)),
            ("revision", .string(subject.revision)),
            ("upstream", .string(subject.upstream)),
            ("matches", .string(subject.matches)),
            ("tag", .string(subject.tag)),
            ("kind", .string(kind.rawValue)),
            ("module", .string(module)),
            ("symbol", .string(symbol)),
            ("message", .string(message)),
            ("group", .string(group)),
            ("upstreamDeclaration", .string(upstream)),
            ("forkDeclaration", .string(fork)),
            ("listed", .bool(review.accepted.contains(self))),
        ])
    }
}
