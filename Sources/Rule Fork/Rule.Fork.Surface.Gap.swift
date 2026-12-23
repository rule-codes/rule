#if Command
    package import JSON
    package import Rule

    extension Rule.Fork.Surface {
        package struct Gap: Swift.Sendable, Swift.Hashable {
            package var kind: Kind
            package var module: Swift.String
            package var symbol: Swift.String
            package var upstream: Swift.String
            package var fork: Swift.String
            package var message: Swift.String
            package var group: Swift.String

            package init(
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
        package func json(of subject: Rule.Fork.Oracle.Subject, in review: Rule.Fork.Review<Self> = .init()) -> JSON {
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
#endif
