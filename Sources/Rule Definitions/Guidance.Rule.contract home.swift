#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `contract home`: Self {
            let statement = "the answer of a rule-codes contract over a vendor lives in that vendor's interface package."
            return Self(
                "contract home",
                statement: statement,
                reason: nil,
                basis: .judgement("R14"),
                fix: nil,
                cases: [
                    .init(
                        "misplaced answer",
                        "\(statement) `‹type›` of `‹contract›` over `‹vendor›` belongs in `‹home›`, behind a trait named for "
                            + "`‹contract›`; `‹owner›` does not hold it. Move the extension there."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "each extension in a regular target of a package that answers a rule-codes contract over a vendor; "
                        + "files with no package or in another kind of target are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "over a vendor, in a product",
                        at: Lint.Place(
                            "Sources/Rule Codes Checkout/Checkout.swift",
                            beside: .init(
                                files: [
                                    "Package.swift": """
                                    let package = Package(
                                        name: "rule-codes-product",
                                        dependencies: [
                                            .package(url: "https://github.com/rule-codes/licensing", branch: "main"),
                                            .package(url: "https://github.com/rule-interfaces/stripe-api", branch: "main"),
                                        ],
                                        targets: [
                                            .target(
                                                name: "Rule Codes Checkout",
                                                dependencies: [
                                                    .product(name: "Licensing", package: "licensing"),
                                                    .product(name: "Stripe", package: "stripe-api"),
                                                ]
                                            )
                                        ]
                                    )
                                    """
                                ],
                                onDisk: true
                            )
                        ),
                        "extension Licensing.Checkout {\n    public init(stripe client: Stripe.Client) {}\n}"
                    ),
                    .outside(
                        "without a package",
                        at: "Sources/Rule Codes Checkout/Checkout.swift",
                        "extension Licensing.Checkout {\n    public init(stripe: Stripe.Client) {}\n}"
                    ),
                    .outside(
                        "test",
                        at: "Tests/Rule Codes Checkout Tests/Checkout.swift",
                        "extension Licensing.Checkout {\n    public init(stripe: Stripe.Client) {}\n}"
                    ),
                ]
            )
        }
    }
#endif
