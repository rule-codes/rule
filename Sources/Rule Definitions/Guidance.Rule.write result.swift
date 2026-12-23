#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `write result`: Self {
            let statement = "A `write { }` closure throws to roll back; it returns no `Result` and catches nothing."
            let reason = "The closure is one transaction, and only an error that leaves it undoes what it wrote."
            return Self(
                "write result",
                statement: statement,
                reason: reason,
                basis: .judgement("Q9"),
                fix: "let the error leave the closure, and return the value.",
                cases: [
                    .init("catches", "This `do` catches. \(statement) \(reason) Fix: let the error leave the closure."),
                    .init("returns a result", "This returns a `Result`. \(statement) \(reason) Fix: return the value, and throw the error."),
                ],
                applies: .always,
                check: .detector(
                    sees: "a `do` with a `catch`, and a returned `Result`, directly in the closure of a `write`",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "catch and result",
                        at: "Sources/Census Store/Store.swift",
                        count: 2,
                        """
                        func save(_ note: Note) async throws {
                          try await database.write { db in
                            do { try Note.insert { note }.execute(db) } catch { log(error) }
                            return Result<Void, Failure>.success(())
                          }
                        }
                        """
                    ),
                    .passes(
                        "throws to roll back",
                        at: "Sources/Census Store/Store.swift",
                        """
                        func save(_ note: Note) async throws {
                          try await database.write { db in try Note.insert { note }.execute(db) }
                          do { try await sync() } catch { log(error) }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
