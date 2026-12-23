#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `swift protocol qualification`: Self {
            Self(
                "swift protocol qualification",
                statement: "stdlib-shadowing protocol reference is unqualified.",
                reason: "Use `Swift::<Protocol>` (or `Swift.<Protocol>`) form (e.g., `some Swift.Sequence<UInt8>` not `some "
                    + "Sequence<UInt8>`; `<E: Swift.Error>` not `<E: Error>`). Shadowing namespaces "
                    + "(`swift-sequence.Sequence`, per-package `Module.Error`) make the bare name resolve to the "
                    + "rule.codes namespace, not the stdlib protocol.",
                basis: .judgement("PLAT-ARCH-022"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "bare `Sequence`, `Collection` and `Error` in inheritance, generic constraints and `some` or `any` "
                        + "types; qualified names and extensions of standard library types are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "bare sequence",
                        at: "Sources/Platform Core/BareSequence.swift",
                        "func consume(_ values: some Sequence<Int>) {}"
                    ),
                    .passes(
                        "qualified sequence",
                        at: "Sources/Platform Core/QualifiedSequence.swift",
                        "func consume(_ values: some Swift.Sequence<Int>) {}"
                    ),
                    .passes(
                        "module selector",
                        at: "Sources/Platform Core/SelectorSequence.swift",
                        "func consume(_ values: some Swift::Sequence<Int>) {}"
                    ),
                    .passes(
                        "module selector error",
                        at: "Sources/Platform Core/SelectorError.swift",
                        "func handle<E: Swift::Error>(_ error: E) {}"
                    ),
                    .passes(
                        "foreign module sequence",
                        at: "Sources/Platform Core/ForeignSequence.swift",
                        "func consume(_ values: some Other::Sequence<Int>) {}"
                    ),
                    .passes(
                        "foreign module error",
                        at: "Sources/Platform Core/ForeignError.swift",
                        "func handle<E: Other::Error>(_ error: E) {}"
                    ),
                    .passes(
                        "declared foreign dotted error",
                        at: "Sources/Platform Core/DeclaredForeignError.swift",
                        "enum Other { protocol Error {} }\nfunc handle<E: Other.Error>(_ error: E) {}"
                    ),
                    .breach(
                        "bare error",
                        at: "Sources/Platform Core/BareError.swift",
                        "func handle<E: Error>(_ error: E) {}"
                    ),
                    .passes(
                        "stdlib extension boundary",
                        at: "Sources/Platform Core/ArrayExtension.swift",
                        "extension Array { func consume(_ values: some Sequence<Int>) {} }"
                    ),
                ]
            )
        }
    }
#endif
