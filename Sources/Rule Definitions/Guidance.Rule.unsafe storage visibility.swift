#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `unsafe storage visibility`: Self {
            Self(
                "unsafe storage visibility",
                statement: "public stored properties of unsafe pointer types MUST be `private` / `internal`, or annotated `@unsafe` "
                    + "to signal a deliberate escape hatch.",
                reason: "Public pointer storage on an Escapable wrapper leaks dangling-pointer risk past the wrapper's lifetime. "
                    + "Prefer exposing a `Span` view; reserve `@unsafe` for explicit escape hatches.",
                basis: .judgement("MEM-SAFE-023"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a public or open property without `@unsafe` whose written type is an unsafe pointer or buffer pointer",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "public pointer",
                        at: "Controls/UnsafeStorageVisibility.swift",
                        """
                        struct Buffer {
                          public let storage: UnsafeMutablePointer<UInt8>
                        }
                        """
                    ),
                    .passes(
                        "private pointer",
                        at: "Controls/UnsafeStorageVisibilityPrivate.swift",
                        """
                        struct Buffer {
                          private let storage: UnsafeMutablePointer<UInt8>
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
