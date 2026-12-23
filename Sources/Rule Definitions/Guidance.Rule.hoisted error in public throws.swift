#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `hoisted error in public throws`: Self {
            Self(
                "hoisted error in public throws",
                statement: "typed-throws positions MUST reference the canonical domain path, never a `__`-prefixed hoisting "
                    + "workaround.",
                reason: "Suppress the rule locally where an older toolchain still makes the workaround strictly necessary.",
                basis: .judgement("API-ERR-007"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a typed `throws` of a public or open declaration whose error name starts with `__`; closures, `do` "
                        + "blocks and bodies are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "internal spelling",
                        at: "Sources/Throws Consumer/PublicHoistedError.swift",
                        "public func read() throws(__ReadError) {}"
                    ),
                    .passes(
                        "canonical spelling",
                        at: "Sources/Throws Consumer/PublicCanonicalError.swift",
                        "public func read() throws(Read.Error) {}"
                    ),
                    .passes(
                        "internal API",
                        at: "Sources/Throws Consumer/InternalHoistedError.swift",
                        "func read() throws(__ReadError) {}"
                    ),
                    .passes(
                        "do statement",
                        at: "Sources/Throws Consumer/DoHoistedError.swift",
                        "public func read() { do throws(__ReadError) { try load() } catch { } }"
                    ),
                    .breach(
                        "public initializer",
                        at: "Sources/Throws Consumer/InitHoistedError.swift",
                        "public struct R { public init() throws(__ReadError) {} }"
                    ),
                ]
            )
        }
    }
#endif
