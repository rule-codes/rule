#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `unchecked sendable without reason`: Self {
            Self(
                "unchecked sendable without reason",
                statement: "An `@unchecked Sendable` conformance states why it is sound in a `// SAFETY:` comment directly above the "
                    + "declaration.",
                reason: "The compiler checks nothing about it, so first remove `@unchecked` and see whether it compiles.",
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "without reason",
                        "first remove `@unchecked` and see whether it compiles. If it does not, state why the conformance is sound in "
                            + "a `// SAFETY:` comment directly above the declaration, naming the invariant (a lock that owns every mutable "
                            + "field, immutability after init, a single-thread platform, an atomic hand-off)."
                    ),
                    .init(
                        "immutable",
                        "every stored property of this type is a `let`, so it likely compiles as plain `Sendable`: remove "
                            + "`@unchecked`. If it does not compile, state why the conformance is sound in a `// SAFETY:` comment directly "
                            + "above the declaration, naming the invariant."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "each `@unchecked Sendable` conformance in `Sources/`; one with a `// SAFETY:` comment above it, a test "
                        + "support folder and a file outside `Sources/` are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "class",
                        at: "Sources/Concurrency Consumer/Box.swift",
                        "final class Box: @unchecked Sendable { var x = 0 }"
                    ),
                    .breach(
                        "extension",
                        at: "Sources/Concurrency Consumer/Box.swift",
                        "extension Box: @unchecked Sendable {}"
                    ),
                    .passes(
                        "checked",
                        at: "Sources/Concurrency Consumer/Box.swift",
                        "final class Box: Sendable { let m = Mutex(0) }"
                    ),
                    .passes(
                        "stated",
                        at: "Sources/Concurrency Consumer/Box.swift",
                        "// SAFETY: the lock owns every mutable field.\n@frozen\nfinal class Box: @unchecked Sendable { var x = 0 }"
                    ),
                    .passes(
                        "in tests",
                        at: "Tests/Concurrency Consumer Tests/Box.swift",
                        "final class Box: @unchecked Sendable { var x = 0 }"
                    ),
                ]
            )
        }
    }
#endif
