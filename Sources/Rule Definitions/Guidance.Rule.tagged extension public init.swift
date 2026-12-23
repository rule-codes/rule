#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `tagged extension public init`: Self {
            Self(
                "tagged extension public init",
                statement: "extensions on `Tagged` MUST NOT provide `public init` — bypasses the brand's bounded invariants.",
                reason: "Callers reaching through an extension init never cross the validation gate the tag owner controls. "
                    + "Drop the init, or move construction behind a validating factory at the brand owner's layer.",
                basis: .judgement("PATTERN-019"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a public initializer in an extension of `Tagged`; protocol witnesses, extensions that bind `Underlying` "
                        + "and not `Tag`, and the vocabulary's own packages are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "exposed initializer",
                        at: "Sources/Raw Value Core/ExposedInitializer.swift",
                        "extension Tagged { public init(rawValue: String) { fatalError() } }"
                    ),
                    .passes(
                        "internal initializer",
                        at: "Sources/Raw Value Core/InternalInitializer.swift",
                        "extension Tagged { init(rawValue: String) { fatalError() } }"
                    ),
                    .passes(
                        "protocol witness boundary",
                        at: "Sources/Raw Value Core/DecodableWitness.swift",
                        "extension Tagged: Decodable { "
                            + "public init(from decoder: any Decoder) throws { fatalError() } }"
                    ),
                ]
            )
        }
    }
#endif
