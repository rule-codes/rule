#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `exported import`: Self {
            Self(
                "exported import",
                statement: "`@_exported` re-exports a module to every consumer and hides the real dependency edge; consumers "
                    + "import what they use.",
                reason: "The one admitted re-export is a whole-module `@_exported public import` in a target's own "
                    + "`Sources/<Target>/exports.swift`.",
                basis: .judgement("SOURCE-EXPORTED-IMPORT"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "each `@_exported` import under `Sources`; a public whole-module one in a target's own "
                        + "`exports.swift` is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "re-export",
                        at: "Sources/Architecture Consumer/Consumer.swift",
                        "@_exported public import Owner"
                    ),
                    .passes(
                        "exports file",
                        at: "Sources/Architecture Consumer/exports.swift",
                        "@_exported public import Owner"
                    ),
                    .breach(
                        "exports file near miss",
                        at: "Sources/Architecture Consumer/exports.swift",
                        count: 2,
                        "@_exported import Owner\n@_exported public import struct Owner.Value"
                    ),
                    .breach(
                        "exports-like file name",
                        at: "Sources/Architecture Consumer/Owner exports.swift",
                        "@_exported public import Owner"
                    ),
                    .passes(
                        "plain",
                        at: "Sources/Architecture Consumer/Consumer.swift",
                        "public import Owner"
                    ),
                    .passes(
                        "test",
                        at: "Tests/Architecture Consumer Tests/exports.swift",
                        "@_exported import Owner"
                    ),
                ]
            )
        }
    }
#endif
