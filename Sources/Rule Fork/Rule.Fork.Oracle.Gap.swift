#if Command
    package import JSON
    package import Rule

    extension Rule.Fork.Oracle {
        package struct Gap: Swift.Sendable, Swift.Hashable {
            package var kind: Kind
            package var file: Swift.String
            package var line: Swift.Int
            package var column: Swift.Int
            package var symbol: Swift.String
            package var message: Swift.String
            package var round: Swift.Int

            package init(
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
