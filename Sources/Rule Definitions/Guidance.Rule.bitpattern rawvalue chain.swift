#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `bitpattern rawvalue chain`: Self {
            Self(
                "bitpattern rawvalue chain",
                statement: "`init(bitPattern:)` whose argument chains through `.rawValue` — including `Int(...)`, `UInt(...)`, "
                    + "`Int.init(...)`, `self.init(...)`, and other syntactic equivalents — bypasses the canonical "
                    + "preference hierarchy.",
                reason: "Prefer `.retag()` / `.map()` (Tier 1/2) before resorting to the [INFRA-002] integration overload — "
                    + "and when you do use the overload, pass the typed value directly: `Int(bitPattern: foo)` not "
                    + "`Int(bitPattern: foo.rawValue)`. If this site IS the [INFRA-002] integration overload definition "
                    + "itself, escalate to supervisor and apply `// swift-linter:disable:next bitpattern rawvalue chain` "
                    + "with a `// REASON: <citation>` continuation.",
                basis: .judgement("CONV-016"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "an argument labelled `bitPattern` that is a `.rawValue` access; the packages that own the vocabulary are "
                        + "passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "labeled raw value",
                        at: "Sources/Raw Value Core/BitPatternRawValue.swift",
                        "let value = Int(bitPattern: index.rawValue)"
                    ),
                    .passes(
                        "typed argument",
                        at: "Sources/Raw Value Core/BitPatternTyped.swift",
                        "let value = Int(bitPattern: index)"
                    ),
                    .passes(
                        "different label",
                        at: "Sources/Raw Value Core/OtherInitializer.swift",
                        "let value = Int(other: index.rawValue)"
                    ),
                    .passes(
                        "nested in an expression",
                        at: "Sources/RawValue Consumer/Shifted.swift",
                        "let value = Int8(bitPattern: UInt8(v.rawValue >> 8))"
                    ),
                ]
            )
        }
    }
#endif
