#if Command
    import Git
    import Rule
    import Rule_Repository_Policy
    import Testing

    enum `Rule.Repository.Policy.Tracked Tests` {}

    extension `Rule.Repository.Policy.Tracked Tests` {
        static let tracked: [Git.Path] = [
            ".github/FUNDING.yml",
            ".github/metadata.yaml",
            ".github/workflows/ci.yml",
            ".gitignore",
            ".spi.yml",
            "LICENSE-COMMERCIAL.md",
            "LICENSE.md",
            "Migrations.lock",
            "NOTICE.md",
            "Package.resolved",
            "Package.swift",
            "README.md",
            "Sources/Core/Core.swift",
            "Sources/Core/Migrations.lock",
            "Sources/Core Schema/Migrations.lock",
            "Tests/Core Tests/Migrations.lock",
            "Sources/Core Shims/include/core.h",
            "Sources/Core Shims/core.c",
            "Sources/Core Shims/module.modulemap",
            "Sources/Core/helper.c",
            "Sources/Core/Core.docc/Core.md",
            "Tests/Core Tests/__Snapshots__/Core Tests/value.1.txt",
            "Tests/Core Tests/Core Tests.swift",
            "Tests/Core Tests/Fixtures/input.json",
            "example/Package.swift",
            "example/README.md",
            "script.sh",
        ]

        static let found: [Git.Path] = [
            "Migrations.lock",
            "NOTICE.md",
            "Package.resolved",
            "Sources/Core/Core.docc/Core.md",
            "Sources/Core/Migrations.lock",
            "Sources/Core/helper.c",
            "Tests/Core Tests/Fixtures/input.json",
            "Tests/Core Tests/__Snapshots__/Core Tests/value.1.txt",
            "script.sh",
        ]

        @Suite
        struct Unit {
            @Test(arguments: ["atom", "standard", "composition", "extensions"])
            func `a library tracks only Swift, its README, licences, .gitignore, YAML and C in a Shims target`(
                class: Swift.String
            ) {
                #expect(Rule.Repository.Policy.Tracked.findings(in: tracked, class: `class`) == found)
            }

            @Test(arguments: ["control", "product", "instance", "host", "fork", "none", ""])
            func `a repository that is not a library is not checked`(class: Swift.String) {
                #expect(Rule.Repository.Policy.Tracked.findings(in: tracked, class: `class`).isEmpty)
            }

            @Test
            func `a finding is counted by its kind`() {
                #expect(
                    Rule.Repository.Policy.Tracked.counts(of: found) == [
                        "*.lock": 2,
                        "NOTICE.md": 1,
                        "*.resolved": 1,
                        "DocC catalog": 1,
                        "C outside a Shims target": 1,
                        "*.json": 1,
                        "snapshot": 1,
                        "*.sh": 1,
                    ]
                )
            }

            @Test
            func `C at the root of a Shims folder outside Sources is not admitted`() {
                let tracked: [Git.Path] = ["Core Shims/core.c", "Sources/Shims Core/core.h"]
                #expect(Rule.Repository.Policy.Tracked.findings(in: tracked, class: "atom") == ["Core Shims/core.c", "Sources/Shims Core/core.h"])
            }
        }
    }
#endif
