#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `database closure type`: Self {
            Self(
                "database closure type",
                statement: "A closure given to the database states its result type when it has more than one statement and returns a value.",
                reason: "Where the compiler had to infer that type it hung, for 27 to 37 minutes, on a name that did not "
                    + "resolve, instead of reporting it.",
                basis: .link("https://github.com/rule-codes/toolchain-issues/issues/68"),
                fix: "write the closure's signature, `{ (db: SQLite.Connection) throws -> Value in … }`, or make its body "
                    + "one expression.",
                applies: .always,
                check: .detector(
                    sees: "a closure passed to `read`, `write`, `writeWithoutTransaction`, `withRollback` or `observe`; "
                        + "that the type is written, not that the body is otherwise easy to type-check",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "untyped multi-statement read",
                        at: "Controls/DatabaseClosureType.swift",
                        """
                        func keys() throws -> [Int] {
                          try database.read { db in
                            if let pattern { return try Text.keys(matching: pattern).fetch.all(db) }
                            return try Text.keys.fetch.all(db)
                          }
                        }
                        """
                    ),
                    .passes(
                        "single return statement read",
                        at: "Controls/DatabaseClosureTypeReturn.swift",
                        """
                        func count() throws -> Int? {
                          try database.read { db in
                            return try Text.count.fetch.one(db)
                          }
                        }
                        """
                    ),
                    .passes(
                        "typed multi-statement read",
                        at: "Controls/DatabaseClosureTypeTyped.swift",
                        """
                        func keys() throws -> [Int] {
                          try database.read { (db: SQLite.Connection) throws -> [Int] in
                            if let pattern { return try Text.keys(matching: pattern).fetch.all(db) }
                            return try Text.keys.fetch.all(db)
                          }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
