#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `store connection seam`: Self {
            Self(
                "store connection seam",
                statement: "A Store target publishes open, migrate, install and contract adapters, the non-throwing static factories that "
                    + "return `Self`; an instance seeds its own values through the store's `install`.",
                reason: nil,
                basis: .judgement(nil),
                fix: "make it internal and reach it through an adapter of the contract, adding a contract method if none says this.",
                applies: .always,
                check: .detector(
                    sees: "public functions of a ` Store` target that take a database or a connection, in a package that declares an "
                        + "`Interface`; `open`, `migrate`, `install`, adapters, protocol witnesses and tests are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "a query that takes a connection",
                        at: Lint.Place(
                            "Sources/Almanac Store/Scope+Exclusion.swift",
                            beside: Lint.Place.Surroundings(files: ["Sources/Almanac/Inbox.swift": "public protocol Interface {}"])
                        ),
                        "extension Scope {\n    public func excludedFiles(_ db: SQLite.Connection) throws -> Set<Int> { [] }\n}"
                    ),
                    .passes(
                        "adapter, lifecycle and internal functions",
                        at: Lint.Place(
                            "Sources/Dossier Store/Desk.swift",
                            beside: Lint.Place.Surroundings(files: ["Sources/Dossier/Desk.swift": "public protocol Interface {}"])
                        ),
                        """
                        extension Desk {
                            public static func sqlite(_ database: SQLite.Database) -> Self { Self() }
                            public static func migrate(_ database: SQLite.Database) throws {}
                            public static func install(_ values: [Int], into database: SQLite.Database) throws {}
                            func rows(_ db: SQLite.Connection) throws -> [Int] { [] }
                        }
                        """
                    ),
                    .passes(
                        "a request's protocol witness",
                        at: Lint.Place(
                            "Sources/Almanac Store/Finance.swift",
                            beside: Lint.Place.Surroundings(files: ["Sources/Almanac/Inbox.swift": "public protocol Interface {}"])
                        ),
                        "public struct Recording: SQLite.Transaction {\n    public func run(_ db: SQLite.Connection) throws {}\n}"
                    ),
                    .passes(
                        "a package with no contract",
                        at: "Sources/Tally Store/Tally.Ruling.swift",
                        "extension Ruling {\n    public static func all(_ database: SQLite.Database) async throws -> [Self] { [] }\n}"
                    ),
                ]
            )
        }
    }
#endif
