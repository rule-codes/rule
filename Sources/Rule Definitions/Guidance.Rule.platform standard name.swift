#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `platform standard name`: Self {
            .`platform standard name`(standard: true)
        }

        public static func `platform standard name`(standard: Bool) -> Self {
            let examples: [Example]
            if standard {
                examples = [
                    .breach(
                        "in a body",
                        at: "Sources/ISO 9945 Kernel Clock/Clock.swift",
                        count: 2,
                        "func now() -> UInt64 { clock_gettime_nsec_np(CLOCK_UPTIME_RAW) }"
                    ),
                    .passes(
                        "of the standard",
                        at: "Sources/ISO 9945 Kernel Clock/Clock.swift",
                        "func now() { var time = timespec(); clock_gettime(CLOCK_MONOTONIC, &time); _ = O_CLOEXEC }"
                    ),
                    .passes(
                        "of the package's own shim",
                        at: "Sources/ISO 9945 Kernel Process/Spawn.swift",
                        "func spawn() { swift_posix_spawn(); iso9945_pipe_close_on_exec() }"
                    ),
                    .passes(
                        "with its source",
                        at: "Sources/ISO 9945 Kernel File/Stats.swift",
                        "// SOURCE: POSIX.1-2024, sys/stat.h, st_mtim\nfunc modified(_ s: stat) -> timespec { s.st_mtimespec }"
                    ),
                    .passes("of a module", at: "Sources/ISO 9945 Kernel/Kernel.swift", "let kernel = ISO_9945::ISO.self"),
                ]
            } else {
                examples = [
                    .outside(
                        "in a package of one system",
                        at: "Sources/Darwin Kernel Clock/Clock.swift",
                        "func now() -> UInt64 { clock_gettime_nsec_np(CLOCK_UPTIME_RAW) }"
                    )
                ]
            }
            return Self(
                "platform standard name",
                statement: "the standard's package calls only what POSIX.1-2024 defines.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "not of the standard",
                        "the standard's package calls only what POSIX.1-2024 defines. `‹name›` is no name of it; move the code that needs "
                            + "it to the package of the system that has it, or, where it spells a feature the standard defines, name the "
                            + "standard on the declaration: `// SOURCE: <document>, <section>`."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "the C names used in a standard's library sources that POSIX.1-2024 does not define; imports, module names, the "
                        + "package's own shims and code under a named source are passed over",
                    repair: .cheap
                ),
                examples: examples
            )
        }
    }
#endif
