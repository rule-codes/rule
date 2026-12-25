#if Command
    import Git
    package import JSON
    import Product_Macro
    package import Rule

    extension Rule.Fork.Surface {
        @Memberwise
        package struct Gap: Swift.Sendable, Swift.Hashable {
            package var kind: Kind
            package var module: Swift.String
            package var symbol: Swift.String
            package var upstream: Swift.String = ""
            package var fork: Swift.String = ""
            package var message: Swift.String
            package var group: Swift.String = ""
        }
    }

    extension Rule.Fork.Surface.Gap {
        package func json(of subject: Rule.Fork.Oracle.Subject, in review: Rule.Fork.Review<Self> = .init()) -> JSON {
            .object([
                ("repository", .string(subject.repository.description)),
                ("revision", .string(subject.revision.description)),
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
