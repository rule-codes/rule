#if Command
    import File_System
    import Rule
    import Tagged
    import Testing

    import struct Swift.String

    @testable import Rule_CI_Validation

    extension Rule.CI.Validation.Readme {
        @Suite
        struct Test {
            @Test func `a declared exemption emits nothing`() throws {
                let repository = Scratch()
                repository.write("no H1 at all\n", to: "README.md")
                #expect(try Rule.CI.Validation.Readme(family: "vendored-upstream").findings(in: repository.subject).isEmpty)
            }

            @Test func `an unset family is a finding not a pass`() throws {
                let repository = Scratch()
                repository.write("# Title\n", to: "README.md")
                let findings = try Rule.CI.Validation.Readme().findings(in: repository.subject)
                #expect(findings.map(\.rule) == ["README-family-unset"])
            }

            @Test func `an unrecognised exemption falls through to unset`() throws {
                let repository = Scratch()
                let findings = try Rule.CI.Validation.Readme(family: "did-not-get-to-it").findings(in: repository.subject)
                #expect(findings.map(\.rule) == ["README-family-unset"])
            }

            @Test func `a missing family E readme is a presence finding`() throws {
                let repository = Scratch()
                let findings = try Rule.CI.Validation.Readme(family: "E").findings(in: repository.subject)
                #expect(findings.map(\.rule) == ["README-presence"])
                #expect(findings.first?.message.contains("family=E") == true)
            }

            @Test func `a missing family F readme is a namespace reservation`() throws {
                let repository = Scratch()
                #expect(try Rule.CI.Validation.Readme(family: "F").findings(in: repository.subject).isEmpty)
            }

            @Test func `the org dot-github repo reads its profile at repo root`() throws {
                let repository = Scratch(repository: .init(owner: "rule-codes", name: ".github"))
                repository.write("# Org\n\nProfile.\n", to: "profile/README.md")
                #expect(try Rule.CI.Validation.Readme(family: "G").findings(in: repository.subject).isEmpty)
            }

            @Test func `any other repo reads the nested org-relative path`() throws {
                let repository = Scratch(repository: .init(owner: "rule-codes", name: "other"))
                repository.write(
                    "# Org\n\n## Installation\n\nforbidden\n",
                    to: ".github/profile/README.md"
                )
                let findings = try Rule.CI.Validation.Readme(family: "G").findings(in: repository.subject)
                #expect(findings.map(\.rule) == ["README-117"])
            }

            func findings(_ profile: String, repository: Rule::Rule.Repository.Slug = .init(owner: "rule-law", name: ".github")) throws -> [Rule.CI.Validation.Finding] {
                let temporary = Scratch(repository: repository)
                temporary.write(profile, to: "profile/README.md")
                return try Rule.CI.Validation.Readme(family: "G").findings(in: temporary.subject)
            }

            @Test func `a start here section is the one allowed`() throws {
                #expect(try findings("# Org\n\nUse this.\n\n## Start here\n\n- a\n").isEmpty)
            }

            @Test func `any other section is a finding`() throws {
                #expect(try findings("# Org\n\n## License\n\nApache.\n").map(\.rule) == ["README-117"])
            }

            @Test func `a code block is a finding`() throws {
                #expect(try findings("# Org\n\n```swift\nlet a = 1\n```\n").map(\.rule) == ["README-117"])
            }

            @Test func `the control organization's profile is not bound`() throws {
                #expect(try findings("# Org\n\n## CI\n\nText.\n", repository: .init(owner: "rule-codes", name: ".github")).isEmpty)
            }

            func rules(_ readme: String) throws -> [Rule.CI.Validation.Code] {
                let temporary = Scratch(repository: .init(owner: "rule-codes", name: "swift-example"))
                temporary.write(readme, to: "README.md")
                return try Rule.CI.Validation.Readme(family: "E").findings(in: temporary.subject).map(\.rule)
            }

            @Test func `the finished shape has no findings`() throws {
                #expect(try rules("# swift-example\n\nUse this.\nSecond line.\n\n## Laws\n\n- A law.\n").isEmpty)
            }

            @Test func `no laws section is fine`() throws {
                #expect(try rules("# swift-example\n\nUse this.\n").isEmpty)
            }

            @Test func `a title that isn't the repository's name is a finding`() throws {
                #expect(try rules("# Example\n\nUse this.\n") == ["README-161"])
            }

            @Test func `the generated shape has no findings`() throws {
                #expect(try rules("# swift-example\n\nUse this.\n\nClass: atom.\n\n## Products\n\n- `Example` (library)\n").isEmpty)
            }

            @Test func `text after the laws heading doesn't count`() throws {
                #expect(try rules("# swift-example\n\nUse this.\n\n## Laws\n\nIntro.\n\nMore.\n").isEmpty)
            }

            @Test func `every corpus directory resolves to a registered rule`() {
                for directory in ["readme-017", "readme-026"].map(File.Path.Component.init(unchecked:)) {
                    #expect(
                        Rule.CI.Validation.Registry.rule(
                            forCorpusDirectory: directory
                        ) != nil
                    )
                }
            }
        }
    }
#endif
