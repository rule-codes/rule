#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `contract by hand`: Self {
            Self(
                "contract by hand",
                statement: "a product's router is derived from its contract.",
                reason: nil,
                basis: .judgement("C4"),
                fix: nil,
                cases: [
                    .init(
                        "routable by hand",
                        "a product's router is derived from its contract. `‹contract›` is an `@Interface` contract, so declare "
                            + "`extension ‹contract›: HTTP.Interface {}` with one `HTTP.Operation` for each operation; it gives the router, "
                            + "the server's answer and the client."
                    ),
                    .init(
                        "client by closures",
                        "`‹contract›` is `HTTP.Interface`, so `‹contract›(sending:)` is its client. `‹target›` builds it by closures; "
                            + "hand `sending:` the function that sends a request."
                    ),
                ],
                applies: .shippedTarget,
                check: .detector(
                    sees: "outside tests, an `HTTP.Routable` conformance written over an `@Interface` contract, and in a "
                        + "`Remote` target an `HTTP.Interface` contract built from closures; a derived router and a client "
                        + "built with `sending:` are passed over, and so is a router in a `Routing` target, whose pages and "
                        + "forms a server answers with HTML or a redirect",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "router written over a contract",
                        at: Lint.Place(
                            "Sources/Census API/Census.Directory+HTTP.Routable.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Census/Census.Directory.swift": "extension Census {\n    @Interface\n"
                                    + "    public struct Directory: Directory.Interface {\n        public protocol Interface {\n"
                                    + "            func home() async throws(Absence) -> Home\n        }\n    }\n}"
                            ])
                        ),
                        "extension Census.Directory: HTTP.Routable {}"
                    ),
                    .passes(
                        "page routes of a site",
                        at: Lint.Place(
                            "Sources/Census Routing/Census.Directory+HTTP.Routable.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Census/Census.Directory.swift": "extension Census {\n    @Interface\n"
                                    + "    public struct Directory: Directory.Interface {\n        public protocol Interface {\n"
                                    + "            func home() async throws(Absence) -> Home\n        }\n    }\n}"
                            ])
                        ),
                        "extension Census.Directory: HTTP.Routable {}"
                    ),
                    .passes(
                        "derived router",
                        at: Lint.Place(
                            "Sources/Census API/Census.Directory+HTTP.Interface.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Census/Census.Directory.swift": "extension Census {\n    @Interface\n"
                                    + "    public struct Directory: Directory.Interface {\n        public protocol Interface {\n"
                                    + "            func home() async throws(Absence) -> Home\n        }\n    }\n}"
                            ])
                        ),
                        "extension Census.Directory: HTTP.Interface {}"
                    ),
                    .breach(
                        "remote built by closures",
                        at: "Sources/Census Remote/Census.Directory.swift",
                        "extension Census.Directory: HTTP.Interface {}\nextension Census.Directory {\n"
                            + "    static func remote(_ client: HTTP.Client) -> Self {\n"
                            + "        Self(home: { () async throws(Absence) -> Home in try await client.home() })\n    }\n}"
                    ),
                    .passes(
                        "remote that sends",
                        at: "Sources/Census Remote/Census.Directory.swift",
                        "extension Census.Directory: HTTP.Interface {}\nextension Census.Directory {\n"
                            + "    init(client: HTTP.Client) { self.init(over: client) }\n}\n"
                            + "let directory = Census.Directory(sending: { request in try await client.send(request) })"
                    ),
                ]
            )
        }
    }
#endif
