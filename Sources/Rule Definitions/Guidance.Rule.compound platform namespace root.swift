#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `compound platform namespace root`: Self {
            Self(
                "compound platform namespace root",
                statement: "top-level compound platform-prefix type (e.g., `LinuxKernel`, `KqueueEventNotification`) fragments "
                    + "the kernel namespace.",
                reason: "Extend the shared `Kernel` namespace via `extension Kernel { ... }` so the platform discriminator "
                    + "lives in the import, not the type name.",
                basis: .judgement("PLAT-ARCH-003"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "the name of each top-level enum, struct, class or actor; a nested type is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "top level",
                        at: "Sources/Platform Core/LinuxKernel.swift",
                        "public enum LinuxKernel {}"
                    ),
                    .passes(
                        "shared namespace",
                        at: "Sources/Platform Core/Kernel.swift",
                        "public enum Kernel {}"
                    ),
                    .passes(
                        "nested boundary",
                        at: "Sources/Platform Core/NestedLinuxKernel.swift",
                        "public enum Outer { public enum LinuxKernel {} }"
                    ),
                ]
            )
        }
    }
#endif
