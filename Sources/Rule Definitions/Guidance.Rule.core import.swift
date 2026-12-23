#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `core import`: Self {
            Self(
                "core import",
                statement: "a core target imports rule.codes packages only.",
                reason: nil,
                basis: .judgement("R2"),
                fix: nil,
                cases: [
                    .init(
                        "Foundation in Words",
                        "a `Words` target imports no Foundation. `‹target›` imports `‹module›`; its texts are `String` values and "
                            + "functions of typed domain values, and amounts, dates and lists are formatted through unicode-cldr."
                    ),
                    .init(
                        "import",
                        "a core target imports rule.codes packages only. `‹target›` imports `‹module›`, ‹kind›; move the code that "
                            + "needs it into an implementation target (`Store`, an adapter, `Site`), and reach Foundation through a `… "
                            + "Foundation Integration` product."
                    ),
                ],
                applies: .shippedTarget,
                check: .detector(
                    sees: "in a core target of a root, an import of Foundation, the C library, a system framework, a file or "
                        + "process package, a database driver, a server or a dependencies library; other targets, leaves and "
                        + "tests are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "foundation in words",
                        at: "Sources/Census Words/Words.swift",
                        "import Foundation\npublic enum Words {}"
                    ),
                    .passes(
                        "unicode cldr in words",
                        at: "Sources/Census Words/Words.swift",
                        "import Unicode_CLDR\npublic enum Words {}"
                    ),
                    .breach(
                        "dependencies in the api",
                        at: "Sources/Census API/API.swift",
                        "import HTTP_Router\nimport Dependencies"
                    ),
                    .passes(
                        "rule codes packages",
                        at: "Sources/Census SQL/Rows.swift",
                        "public import SQL\nimport Interface\nimport HTML"
                    ),
                    .outside(
                        "foundation in an implementation",
                        at: "Sources/Census Mail/Mail.swift",
                        "import Foundation"
                    ),
                    .outside(
                        "a test target",
                        at: "Tests/Census Words Tests/Words Tests.swift",
                        "import Foundation"
                    ),
                ]
            )
        }
    }
#endif
