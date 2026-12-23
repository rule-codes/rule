#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `platform namespace`: Self {
            .`platform namespace`(platform: false)
        }

        public static func `platform namespace`(platform: Bool) -> Self {
            let examples: [Example]
            if platform {
                examples = [
                    .outside(
                        "in a platform package",
                        at: "Sources/POSIX Kernel/POSIX.Kernel.IO.Read.swift",
                        "extension POSIX.Kernel.IO.Read {}"
                    ),
                    .outside(
                        "in the holder of the role kernel",
                        at: "Sources/Kernel Thread/Kernel.Thread.swift",
                        "#if os(Linux)\npublic typealias Thread = Linux.Kernel.Thread\n#endif"
                    ),
                ]
            } else {
                examples = [
                    .breach(
                        "in a user above kernel",
                        at: "Sources/Motion Take File/Motion.Take.swift",
                        "let size: POSIX.Kernel.File.Size = 0"
                    ),
                    .breach(
                        "inside an os condition",
                        at: "Sources/Thread/Thread.Executor.swift",
                        "#if os(Linux)\nlet affinity = Linux.Kernel.Thread.Affinity.self\n#endif"
                    ),
                    .breach("in a call", at: "Sources/Process/Process.Exit.swift", "func exit() { Windows.Kernel.Process.Exit.now(0) }"),
                    .passes(
                        "module qualified kernel",
                        at: "Sources/Motion Take File/Motion.Take.swift",
                        "let size: Kernel::Kernel.File.Size = 0"
                    ),
                    .passes("kernel", at: "Sources/Motion Take File/Motion.Take.swift", "let size: Kernel.File.Size = 0"),
                ]
            }
            return Self(
                "platform namespace",
                statement: "only platform code names a platform namespace.",
                reason: "Where `Kernel` lacks the call, add it to the kernel package.",
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "outside platform code",
                        "only platform code names a platform namespace. `‹name›.Kernel` is named in a repository that is neither a "
                            + "platform package nor the holder of the role kernel; write `Kernel`, also inside `#if os(...)`. Where "
                            + "`Kernel` lacks the call, add it to the kernel package."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "each `Kernel` of `POSIX`, `Windows`, `Darwin` or `Linux` outside a platform package and the holder of the role "
                        + "kernel; package manifests are passed over",
                    repair: .cheap
                ),
                examples: examples
            )
        }
    }
#endif
