#if Command
    import Git
    import Rule
    import Rule_Repository_Policy
    import Testing

    extension Rule.Repository.Policy.Index {
        @Suite
        struct Test {
            static let repository = Rule::Rule.Repository.Slug("rule-codes/core")!

            @Test
            func `a kind of file a library does not track fails validate`() {
                let findings = Rule.Repository.Policy.Index.findings(
                    in: ["Package.swift", "README.md", "NOTICE.md", "Sources/Core/Core.swift"],
                    repository: Self.repository,
                    class: "atom"
                )
                let kinds = findings.filter { $0.code == "FILE-KIND-001" }
                #expect(kinds.map(\.refuses) == [true])
            }

            @Test
            func `tool state fails validate and prose alone does not`() {
                let findings = Rule.Repository.Policy.Index.findings(
                    in: [".swiftpm/xcode/xcshareddata/xcschemes/core.xcscheme", "Notes/notes.md"],
                    repository: Self.repository,
                    class: "product"
                )
                #expect(findings.map(\.code) == ["TOOL-STATE-001", "PROSE-001"])
                #expect(findings.map(\.refuses) == [true, false])
            }

            @Test
            func `a library that tracks only admitted files has no finding`() {
                let findings = Rule.Repository.Policy.Index.findings(
                    in: ["Package.swift", "README.md", "LICENSE.md", ".gitignore", "Sources/Core/Core.swift"],
                    repository: Self.repository,
                    class: "atom"
                )
                #expect(findings.isEmpty)
            }
        }
    }
#endif
