#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `performance suite serialized`: Self {
            Self(
                "performance suite serialized",
                statement: "performance suites MUST carry `.serialized` to prevent parallel execution variance from polluting "
                    + "timing measurements.",
                reason: nil,
                basis: .judgement("SWIFT-TEST-004"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a type named `Performance` whose `@Suite` has no `.serialized`, or that holds a `@Test` and has no `@Suite`",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "missing trait",
                        at: "Tests/Testing Tests/Performance Tests.swift",
                        "@Suite struct Performance {}"
                    ),
                    .passes(
                        "trait",
                        at: "Tests/Testing Tests/Performance Tests.swift",
                        "@Suite(.serialized) struct Performance {}"
                    ),
                    .passes(
                        "different suite",
                        at: "Tests/Testing Tests/Benchmark Tests.swift",
                        "@Suite struct Benchmark {}"
                    ),
                ]
            )
        }
    }
#endif
