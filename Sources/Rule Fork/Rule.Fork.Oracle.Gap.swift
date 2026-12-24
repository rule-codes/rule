#if Command
    package import JSON
    import Product_Macro
    package import Rule

    extension Rule.Fork.Oracle {
        @Memberwise
        package struct Gap: Swift.Sendable, Swift.Hashable {
            package var kind: Kind
            package var file: Swift.String = ""
            package var line: Swift.Int = 0
            package var column: Swift.Int = 0
            package var symbol: Swift.String = ""
            package var message: Swift.String
            package var round: Swift.Int = 0
        }
    }

    extension Rule.Fork.Oracle.Gap {
        package func json(of subject: Rule.Fork.Oracle.Subject, in review: Rule.Fork.Review<Self> = .init()) -> JSON {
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
#endif
