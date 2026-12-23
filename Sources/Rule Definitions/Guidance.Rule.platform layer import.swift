#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `platform layer import`: Self {
            Self(
                "platform layer import",
                statement: "non-platform-stack source imports a platform-specific L2-spec or L3-policy module directly.",
                reason: "Consumers MUST import the L3-unifier surface (`import Kernel`, `import IO`, etc.), never "
                    + "`Apple_Darwin`, `Linux_Kernel`, `Microsoft_Windows_32`, `ISO_9945`, `Darwin_Kernel`, `Linux`, "
                    + "`Windows_Kernel`, `POSIX` or `POSIX_Kernel`. The platform stack (L1 platform atoms, L2 spec, "
                    + "L3-policy, L3-unifier, `swift-file-system`) exists precisely so the rest of the ecosystem doesn't "
                    + "need these imports.",
                basis: .judgement("PLAT-ARCH-008"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "the first import of each listed platform module in a file; platform stack packages, tests, "
                        + "experiments, examples, manifests and hidden directories are passed over, and so is `ISO_9945` when "
                        + "a file uses only its utility or glob namespace",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "direct policy module",
                        at: "Sources/Consumer Core/DirectPolicyImport.swift",
                        "import POSIX_Kernel"
                    ),
                    .passes(
                        "unifier surface",
                        at: "Sources/Consumer Core/KernelImport.swift",
                        "import Kernel"
                    ),
                    .passes(
                        "iso 9945 utility namespace",
                        at: "Sources/Consumer Core/UtilityImport.swift",
                        "public import ISO_9945\npublic import ISO_9945_Utility\nlet name: ISO_9945.Utility.Name? = nil"
                    ),
                    .passes(
                        "iso 9945 glob namespace",
                        at: "Sources/Consumer Core/GlobImport.swift",
                        "public import ISO_9945\npublic import ISO_9945_Glob\nlet glob = ISO_9945.Glob.self"
                    ),
                    .passes(
                        "iso 9945 incidental kernel text",
                        at: "Sources/Consumer Core/IncidentalText.swift",
                        "public import ISO_9945\npublic import ISO_9945_Utility\n// ISO_9945.Kernel is not used here\n"
                            + "let note = \"ISO_9945.Kernel\"\nlet name: ISO_9945.Utility.Name? = nil"
                    ),
                    .breach(
                        "iso 9945 kernel use",
                        at: "Sources/Consumer Core/KernelUse.swift",
                        "public import ISO_9945\npublic import ISO_9945_Utility\nlet kernel: ISO_9945.Kernel? = nil"
                    ),
                    .breach(
                        "iso 9945 kernel use with whitespace",
                        at: "Sources/Consumer Core/KernelWhitespace.swift",
                        "public import ISO_9945\npublic import ISO_9945_Utility\nlet name: ISO_9945.Utility.Name? = nil\n"
                            + "let kernel = ISO_9945\n    .Kernel.self"
                    ),
                    .breach(
                        "iso 9945 kernel use with module selector",
                        at: "Sources/Consumer Core/KernelSelector.swift",
                        "public import ISO_9945\npublic import ISO_9945_Utility\nlet kernel: ISO_9945::ISO_9945.Kernel? = nil"
                    ),
                    .breach(
                        "iso 9945 utility import without use",
                        at: "Sources/Consumer Core/UnusedUtility.swift",
                        "public import ISO_9945\npublic import ISO_9945_Utility\nlet value = 1"
                    ),
                    .breach(
                        "iso 9945 unrelated core member",
                        at: "Sources/Consumer Core/UnrelatedCore.swift",
                        "public import ISO_9945\npublic import ISO_9945_Utility\nlet name: ISO_9945.Utility.Name? = nil\n"
                            + "let other: ISO_9945.Errno? = nil"
                    ),
                    .passes(
                        "test boundary",
                        at: "Tests/Consumer Tests/PolicyFixture.swift",
                        "import POSIX_Kernel"
                    ),
                ]
            )
        }
    }
#endif
