#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `canonical settings tail`: Self {
            .`canonical settings tail`(fork: false)
        }

        public static var `canonical settings tail in fork`: Self {
            .`canonical settings tail`(fork: true)
        }

        public static func `canonical settings tail`(fork: Bool) -> Self {
            let bare = "let package = Package(name: \"Fixture\")\n"
            let head = bare + "\n"
            let tail = fork ? canonicalSettingsTailInFork : canonicalSettingsTailText
            let warning: String = """
                // rule-codes/toolchain-issues#104: an import a macro expansion uses is reported as unused.
                for target in package.targets where target.name == "Fixture" {
                    target.swiftSettings = (target.swiftSettings ?? []) + [.treatWarning("UnusedImportAccess", as: .warning)]
                }

                """
            var examples: [Example]
            if fork {
                let upstream: String = """
                    for target in package.targets where target.type == .test {
                        target.swiftSettings = (target.swiftSettings ?? []) + [
                            .enableUpcomingFeature("ExistentialAny"),
                        ]
                    }

                    """
                let both: String = head + tail + "\n"
                examples = [
                    .passes("in fork own loop", at: "Package.swift", head + tail),
                    .passes("in fork own and upstream loop", at: "Package.swift", both + upstream),
                    .breach(
                        "in fork upstream loop over libraries",
                        at: "Package.swift",
                        both + upstream.replacing("target.type == .test", with: "target.type == .regular")
                    ),
                    .breach("in fork missing", at: "Package.swift", bare),
                ]
            } else {
                let drifted: String =
                    head + "for target in package.targets {\n" + "    target.swiftSettings = [.strictMemorySafety()]\n"
                    + "}\n"
                examples = [
                    .passes("canonical", at: "Package.swift", head + tail),
                    .breach("missing", at: "Package.swift", bare),
                    .breach("drifted", at: "Package.swift", drifted),
                ]
            }
            let manifest: String = head + tail + "\n"
            examples += [
                .passes("then a warning block that names its issue", at: "Package.swift", manifest + warning),
                .breach(
                    "then a warning block without an issue",
                    at: "Package.swift",
                    manifest + warning.replacing("rule-codes/toolchain-issues#104", with: "a bug")
                ),
                .breach(
                    "then a block that sets more than one warning",
                    at: "Package.swift",
                    manifest + warning.replacing("as: .warning)]", with: "as: .warning), .define(\"EXTRA\")]")
                ),
            ]
            return Self(
                "canonical settings tail",
                statement: "A manifest ends with the canonical settings tail.",
                reason: "This rule's repair rewrites the tail to the canonical shape.",
                basis: .judgement("PACKAGE-SETTINGS-TAIL"),
                fix: nil,
                cases: [
                    .init(
                        "missing",
                        "the manifest must end with the canonical settings tail; this rule's repair rewrites it to the "
                            + "canonical shape."
                    ),
                    .init(
                        "drifted",
                        "the settings tail differs from the canonical shape; this rule's repair rewrites it to the "
                            + "canonical shape."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "the text of each package manifest from its settings loop on; warning blocks that name their toolchain issue "
                        + "are passed over, and in a fork one upstream loop over the tests",
                    repair: .cheap
                ),
                examples: examples
            )
        }
    }
#endif
