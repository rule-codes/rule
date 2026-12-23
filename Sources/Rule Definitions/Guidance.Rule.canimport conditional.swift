#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `canimport conditional`: Self {
            Self(
                "canimport conditional",
                statement: "platform identity check uses `#if canImport(...)` on a platform-prefixed module — `canImport` "
                    + "evaluates against module resolution (varies by build system); platform identity is what `#if "
                    + "os(...)` is for (evaluates against the target triple).",
                reason: "Reserve `canImport` for module availability: optional feature modules (`SwiftUI`, `Combine`, etc.) "
                    + "and the raw C-library trellis (`#if canImport(Darwin) || canImport(Glibc) || canImport(Musl)`), "
                    + "which is genuine module availability — `os(Linux)` cannot distinguish Glibc from Musl. Rule "
                    + "platform-prefixed modules (`Apple_Darwin` etc.) are the forbidden shape.",
                basis: .judgement("PATTERN-004a"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a `canImport` of a platform module in the condition of an `#if` clause; C library modules, and a "
                        + "clause inside one that asks `os(…)`, are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "platform module",
                        at: "Sources/Platform Core/LinuxAvailability.swift",
                        "#if canImport(Linux)\nimport Linux\n#endif"
                    ),
                    .passes(
                        "c library availability",
                        at: "Sources/Platform Core/LibcAvailability.swift",
                        "#if canImport(Glibc)\nimport Glibc\n#endif"
                    ),
                    .passes(
                        "inside an os guard",
                        at: "Sources/Platform Core/Guarded.swift",
                        "#if os(Linux)\n#if canImport(Linux)\nimport Linux\n#endif\n#endif"
                    ),
                    .passes(
                        "os boundary",
                        at: "Sources/Platform Core/OperatingSystem.swift",
                        "#if os(Linux)\nimport Glibc\n#endif"
                    ),
                ]
            )
        }
    }
#endif
