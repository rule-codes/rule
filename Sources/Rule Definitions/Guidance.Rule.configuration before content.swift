#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `configuration before content`: Self {
            Self(
                "configuration before content",
                statement: "configuration-bearing parameters (`Options`, `Configuration`, `Context`) MUST sit at first OR last "
                    + "non-closure position.",
                reason: "Middle placement breaks SE-0286 forward-scan with trailing closures and obscures the "
                    + "configuration's role (primary input vs. modifier). Move the parameter to position 0 (primary input) "
                    + "or to the last non-closure slot (modifier, with a default).",
                basis: .judgement("API-IMPL-014"),
                fix: nil,
                applies: .not(.path(containing: "/Generated/")),
                check: .detector(
                    sees: "a parameter of a function or initializer whose type name ends in `Options`, `Configuration` or "
                        + "`Context`, standing neither first nor last among the non-closure parameters; a file under a folder named Generated is "
                        + "passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "middle",
                        at: "Sources/Closure Core/MiddleConfiguration.swift",
                        "func perform(on target: Target, options: Options, mode: Mode) {}"
                    ),
                    .passes(
                        "first",
                        at: "Sources/Closure Core/FirstConfiguration.swift",
                        "func perform(options: Options, target: Target, mode: Mode) {}"
                    ),
                    .passes(
                        "before closure",
                        at: "Sources/Closure Core/ClosureConfiguration.swift",
                        "func perform(target: Target, options: Options, body: () -> Void) {}"
                    ),
                    .outside(
                        "in a generated file",
                        at: "Sources/Vendor/Generated/Vendor.Types.1.swift",
                        "func perform(on target: Target, options: Options, mode: Mode) {}"
                    ),
                ]
            )
        }
    }
#endif
