#if Command
    import Git
    package import JSON
    import Product_Macro
    package import Rule

    extension Rule.Fork.Input {
        @Memberwise
        package struct Gap: Swift.Sendable, Swift.Hashable {
            package var cause: Swift.String
            package var numbers: [Swift.Int]
            package var message: Swift.String
        }
    }

    extension Rule.Fork.Input.Gap {
        package var symbol: Swift.String { cause.isEmpty ? "input \(numbers.first ?? 0)" : cause }

        package func json(of subject: Rule.Fork.Oracle.Subject, listed: Swift.Bool) -> JSON {
            .object([
                ("repository", .string(subject.repository.description)),
                ("revision", .string(subject.revision.description)),
                ("upstream", .string(subject.upstream)),
                ("matches", .string(subject.matches)),
                ("tag", .string(subject.tag)),
                ("kind", .string(Rule.Fork.Difference.Kind.input.rawValue)),
                ("symbol", .string(symbol)),
                ("inputs", .number(numbers.count)),
                ("listed", .bool(listed)),
                ("message", .string(message)),
            ])
        }
    }
#endif
