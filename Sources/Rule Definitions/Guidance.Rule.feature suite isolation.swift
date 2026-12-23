#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `feature suite isolation`: Self {
            Self(
                "feature suite isolation",
                statement: "a feature's tests run in parallel and off the main actor, as the feature does.",
                reason: nil,
                basis: .judgement("IS2"),
                fix: nil,
                applies: .`feature tests`,
                check: .detector(
                    sees: "`@MainActor` and `@Suite(.serialized)` on a struct, class or extension in a `… Feature Tests` target",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "main actor and serialized",
                        at: "Tests/Census Feature Tests/Shelf Tests.swift",
                        count: 2,
                        "import Testing\n@MainActor @Suite(.serialized) struct `Shelf Tests` {\n"
                            + "  @Test func `adds a book`() async {}\n}"
                    ),
                    .passes(
                        "parallel",
                        at: "Tests/Census Feature Tests/Shelf Tests.swift",
                        "import Testing\n@Suite struct `Shelf Tests` {\n  @Test func `adds a book`() async {}\n}"
                    ),
                    .outside(
                        "a view test in a leaf",
                        at: "census-app/Tests/Census SwiftUI Tests/Shelf Tests.swift",
                        "import Testing\n@MainActor @Suite struct `Shelf Tests` {}"
                    ),
                ]
            )
        }
    }
#endif
