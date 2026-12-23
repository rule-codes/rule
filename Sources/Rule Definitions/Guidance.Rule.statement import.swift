#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `statement import`: Self {
            Self(
                "statement import",
                statement: "A file that runs a statement imports the package that names it.",
                reason: "`sql edge` judges where a statement runs only in a file that imports a SQL module.",
                basis: .judgement("Q7"),
                fix: "import the target that names the statement.",
                applies: .not(.any([.sql, .tests, .directory("Hosts"), .target(ending: " Schema")])),
                check: .detector(
                    sees: "a call that runs a statement, in a file that imports no SQL module",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "missing",
                        at: "Sources/Census Store/Store+pending.swift",
                        """
                        import Census
                        extension Census.Store {
                          func pending() async throws -> [Letter] { try await database.read { db in try Letter.pending.fetchAll(db) } }
                        }
                        """
                    ),
                    .outside(
                        "present",
                        at: "Sources/Census Store/Store+pending.swift",
                        """
                        import Census_SQL
                        import SQLite
                        extension Census.Store {
                          func pending() async throws -> [Letter] { try await database.read { db in try Letter.pending.fetchAll(db) } }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
