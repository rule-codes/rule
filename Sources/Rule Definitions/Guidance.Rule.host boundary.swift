#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `host boundary`: Self {
            Self(
                "host boundary",
                statement: "A host repository holds multi-product assembly only: opening stores, mapping hosts to instances, and mounting "
                    + "each product's `Site`.",
                reason: nil,
                basis: .judgement("R6"),
                fix: nil,
                cases: [
                    .init(
                        "public type",
                        citing: ["R6", "L8"],
                        "the public type `‹name›` is not a composition, a command or a failure in a host repository. A host holds "
                            + "assembly only: opening stores, mapping hosts to instances and mounting each product's `Site`. Fix: move the "
                            + "type, with what it does, into the owning product root or `rule.codes`."
                    ),
                    .init(
                        "response body",
                        citing: ["R6", "L8"],
                        "this call builds a response body in a host repository. A host holds assembly only: opening stores, mapping "
                            + "hosts to instances and mounting each product's `Site`. Fix: move the response into the owning product's "
                            + "`Site` or `rule.codes`."
                    ),
                    .init(
                        "payload parser",
                        citing: ["R6", "L8"],
                        "`‹name›` parses a payload in a host repository. A host holds assembly only: opening stores, mapping hosts to "
                            + "instances and mounting each product's `Site`. Fix: move the parser into the product that owns the payload."
                    ),
                    .init(
                        "statement of SQL",
                        citing: ["R6", "L8"],
                        "this string is a statement of SQL in a host repository. A host holds assembly only: opening stores, mapping "
                            + "hosts to instances and mounting each product's `Site`. Fix: move the statement into the owning product's "
                            + "store, written with typed SQL."
                    ),
                    .init(
                        "import",
                        citing: ["R6", "L8"],
                        "`‹module›` is imported by `‹target›` in a host repository. A host repository holds multi-product assembly "
                            + "only: opening stores, mapping hosts to instances, and mounting each product's `Site`. Fix: move SQL queries, "
                            + "HTML/CSS/SVG pages and UI code into the owning product root or `rule.codes`."
                    ),
                ],
                applies: .any([.packageFile, .`host target`]),
                check: .detector(
                    sees: "in a host's manifest, the imports of its targets; in a source of a ` Host` target, public types, response "
                        + "bodies, payload parsers and SQL statements",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "SQL macros and HTML CSS in a host repository",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Acme Host/Assembly.swift": "import SQL_Macros\nimport HTML_CSS\nimport SwiftUI"
                            ])
                        ),
                        count: 3,
                        #"let package = Package(name: "acme-host", targets: [.target(name: "Acme Host")])"#
                    ),
                    .passes(
                        "assembly imports in a host repository",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Acme Host/Assembly.swift": "import HTML_Site\nimport HTTP_Server\nimport PostgreSQL"
                            ])
                        ),
                        #"let package = Package(name: "acme-host", targets: [.target(name: "Acme Host")])"#
                    ),
                    .passes(
                        "product repository is not a host",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(files: ["Sources/Acme Books HTML/Page.swift": "import HTML_CSS\nimport SVG"])
                        ),
                        #"let package = Package(name: "acme.books", targets: [.target(name: "Acme Books HTML")])"#
                    ),
                    .outside(
                        "outside a target of a host",
                        at: "Sources/Acme Books/Page.swift",
                        "import SQL_Macros"
                    ),
                    .breach(
                        "SQL, a response body, a parser and a type that is no composition",
                        at: "Sources/Acme Host/Shop.swift",
                        count: 4,
                        """
                        public struct Shop { public init() {} }
                        let query = "SELECT id FROM plans"
                        func page() -> Response { Response(status: .ok, body: "x") }
                        func read(_ data: Data) throws { _ = try JSONDecoder().decode(Payload.self, from: data) }
                        """
                    ),
                    .passes(
                        "a composition, a command and a failure are assembly",
                        at: "Sources/Acme Host/Assembly.swift",
                        """
                        public struct Host { public init() {} }
                        public enum MountFailure: Error { case missing }
                        public struct Serve: AsyncParsableCommand { public init() {} }
                        struct Helper {}
                        let note = "Update the readme"
                        """
                    ),
                ]
            )
        }
    }
#endif
