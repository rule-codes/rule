#if Command
    import Git
    import Rule
    import Rule_Repository_Policy
    import Testing

    extension Rule.Repository.Policy.Tooling {
        @Suite
        struct Test {
            @Test
            func `a tracked file under swiftpm at any depth is a finding, and a name that only contains it is not`() {
                let tracked: [Git.Path] = [
                    "Package.swift",
                    ".swiftpm/xcode/xcshareddata/xcschemes/swift-sqlite-Package.xcscheme",
                    "Sources/Core/Value.swift",
                    "Tests/Fixture/.swiftpm/configuration/mirrors.json",
                    "Sources/Core/swiftpm.swift",
                    ".swiftpm-notes/readme.txt",
                ]
                #expect(
                    Rule.Repository.Policy.Tooling.findings(in: tracked) == [
                        ".swiftpm/xcode/xcshareddata/xcschemes/swift-sqlite-Package.xcscheme",
                        "Tests/Fixture/.swiftpm/configuration/mirrors.json",
                    ]
                )
            }
        }
    }
#endif
