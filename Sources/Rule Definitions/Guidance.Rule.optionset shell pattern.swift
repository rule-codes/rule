#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `optionset shell pattern`: Self {
            Self(
                "optionset shell pattern",
                statement: "OptionSet type body contains a `static let X = Self(rawValue: …)` platform-constant declaration.",
                reason: "Move platform constants to an extension to preserve the shell + values shape: L1 (or shared) "
                    + "declares the empty shell, L2 / per-platform packages add constants via extension. Authors get "
                    + "cross-platform layering for free; consumers see the shell once, the platform vocabulary at each "
                    + "layer.",
                basis: .judgement("PLAT-ARCH-013"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "the static properties in the body of a struct that conforms to `OptionSet` and are built with "
                        + "`rawValue:`; those declared in an extension are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "value in shell",
                        at: "Sources/Platform Core/OptionsShell.swift",
                        "struct Options: OptionSet { let rawValue: Int; "
                            + "static let create = Self(rawValue: 1) }"
                    ),
                    .passes(
                        "value in extension",
                        at: "Sources/Platform Core/OptionsValues.swift",
                        "struct Options: OptionSet { let rawValue: Int }; "
                            + "extension Options { static let create = Self(rawValue: 1) }"
                    ),
                    .passes(
                        "non-optionset",
                        at: "Sources/Platform Core/Holder.swift",
                        "struct Holder { let rawValue: Int; static let create = Self(rawValue: 1) }"
                    ),
                ]
            )
        }
    }
#endif
