#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `fetched keys`: Self {
            Self(
                "fetched keys",
                statement: "Rows that `fetch.all` read do not go back to the database as values of the next statement.",
                reason: "They cross twice, each is a bound value of its own, and an engine allows a limited number of those.",
                basis: .link("https://sqlite.org/limits.html#max_variable_number"),
                fix: "keep the first statement a query and give it to the second, `Page.where { "
                    + "$0.document.in(documents.select { $0.id }) }`, or join the two.",
                applies: .not(.tests),
                check: .detector(
                    sees: "fetched rows, or keys taken from them, in a later statement of the same function. The rows a "
                        + "write returned are not read: that write has run",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "bound into the next statement",
                        at: "Sources/Controls Store/Pages.swift",
                        """
                        func pages(_ db: borrowing SQLite.Connection) throws -> [Page] {
                          let ids = try Document.mine.select { $0.id }.fetch.all(db)
                          return try Page.where { $0.document.in(ids) }.fetch.all(db)
                        }
                        """
                    ),
                    .breach(
                        "taken from fetched rows",
                        at: "Sources/Controls Store/Details.swift",
                        """
                        func details(_ db: borrowing SQLite.Connection) throws -> [Detail] {
                          let documents = try Document.mine.fetch.all(db)
                          let ids = Set(documents.map(\\.id))
                          return Detail.all(documents, try Page.among(ids).fetch.all(db))
                        }
                        """
                    ),
                    .passes(
                        "left as a query",
                        at: "Sources/Controls Store/Queries.swift",
                        """
                        func details(_ db: borrowing SQLite.Connection) throws -> [Detail] {
                          let documents = Document.mine
                          let pages = try Page.where { $0.document.in(documents.select { $0.id }) }.fetch.all(db)
                          return Detail.all(try documents.fetch.all(db), pages)
                        }
                        """
                    ),
                    .passes(
                        "of a write",
                        at: "Sources/Controls Store/Take.swift",
                        """
                        func take(_ db: borrowing SQLite.Connection) throws -> [Page] {
                          let ids = try Document.update { $0.lease = 1 }.returning { $0.id }.fetch.all(db)
                          return try Page.where { $0.document.in(ids) }.fetch.all(db)
                        }
                        """
                    ),
                    .outside(
                        "in a test file",
                        at: "Tests/Controls Store Tests/Pages Tests.swift",
                        """
                        let ids = try Document.fetch.all(db)
                        let pages = try Page.among(ids).fetch.all(db)
                        """
                    ),
                ]
            )
        }
    }
#endif
