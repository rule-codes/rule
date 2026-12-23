#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `contract route`: Self {
            Self(
                "contract route",
                statement: "a client call has one HTTP form, in `API`; the server and `Remote` read the same definition.",
                reason: nil,
                basis: .judgement("C4"),
                fix: nil,
                applies: .shippedTarget,
                check: .detector(
                    sees: "in the primary target of a root that has a `Remote` target, each operation of a client or remote "
                        + "contract that has no route in `API`; derived contracts, stores, leaves and tests are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "an operation the api does not route",
                        at: Lint.Place(
                            "Sources/Census/Census.Directory.swift",
                            beside: .init(
                                files: [
                                    "Package.swift": """
                                    let package = Package(
                                        name: "census",
                                        targets: [
                                            .target(name: "Census"),
                                            .target(name: "Census API", dependencies: ["Census"]),
                                            .target(name: "Census Remote", dependencies: ["Census", "Census API"]),
                                        ]
                                    )
                                    """,
                                    "Sources/Census API/JSON.Body.swift": "struct Body {}",
                                    "Sources/Census Remote/Census.Directory.swift": """
                                    extension Census.Directory {
                                        public init(remote client: HTTP.Client) { fatalError() }
                                    }
                                    """,
                                ],
                                onDisk: true
                            )
                        ),
                        """
                        extension Census {
                            @Interface
                            public struct Directory: Directory.Interface, Sendable {
                                public protocol Interface {
                                    func home() async throws(Absence) -> Home
                                }
                            }
                        }
                        """
                    ),
                    .outside(
                        "a contract outside a product with a remote",
                        at: "census-app/Sources/Census App/Directory.swift",
                        "@Interface\npublic struct Directory: Directory.Interface {\n    public protocol Interface {\n"
                            + "        func home() async throws(Absence) -> Home\n    }\n}"
                    ),
                ]
            )
        }
    }
#endif
