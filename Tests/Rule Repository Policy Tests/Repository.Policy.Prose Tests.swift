#if Command
    import Git
    import Rule
    import Rule_Repository_Policy
    import Tagged
    import Testing

    enum `Rule.Repository.Policy.Prose Tests` {}

    extension `Rule.Repository.Policy.Prose Tests` {
        @Suite
        struct Unit {
            @Test
            func
                `prose outside README and LICENSE is a finding, and DocC catalogs and non-markdown files are not`()
            {
                let tracked: [Git.Path] = [
                    "README.md",
                    "LICENSE.md",
                    "LICENSE-COMMERCIAL.md",
                    "NOTICE.md",
                    "Package.swift",
                    "NOTES.md",
                    "Sources/Core/README.md",
                    "Docs/design.markdown",
                    "Research/INVESTIGATION-ARC.MD",
                    "CONTRIBUTING.md",
                    ".github/PULL_REQUEST_TEMPLATE.md",
                    "Sources/Core/Core.docc/Core.md",
                    "Sources/Statute/Statute.docc/Articles/Article 1.md",
                    "Sources/Core/markdown.swift",
                    "README.md.txt",
                    "Tests/Core Tests/Fixtures/valid/MANIFEST.md",
                    ".github/scripts/tests/fixtures/skill-links/pass/alpha/SKILL.md",
                    "Tests/Core Tests/NOTES.md",
                    "Fixtures/notes.md",
                ]
                let repository: Rule::Rule.Repository.Slug = .init(owner: "rule-codes", name: "affine")
                let findings = Rule.Repository.Policy.Prose.findings(in: tracked, repository: repository)
                #expect(
                    findings == [
                        ".github/PULL_REQUEST_TEMPLATE.md",
                        "CONTRIBUTING.md",
                        "Docs/design.markdown",
                        "Fixtures/notes.md",
                        "NOTES.md",
                        "Research/INVESTIGATION-ARC.MD",
                        "Sources/Core/README.md",
                        "Tests/Core Tests/NOTES.md",
                    ]
                )
            }

            @Test
            func
                `an organization's .github repository admits its community-health files and templates, and nothing else`()
            {
                let tracked: [Git.Path] = [
                    "profile/README.md",
                    "SECURITY.md",
                    "CONTRIBUTING.md",
                    "CODE_OF_CONDUCT.md",
                    ".github/ISSUE_TEMPLATE/bug.md",
                    ".github/pull_request_template.md",
                    "ISSUE_TEMPLATE/feature.md",
                    "brand/README.md",
                    "profile/NOTES.md",
                ]
                let repository: Rule::Rule.Repository.Slug = .init(owner: "rule-codes", name: ".github")
                let findings = Rule.Repository.Policy.Prose.findings(in: tracked, repository: repository)
                #expect(findings == ["brand/README.md", "profile/NOTES.md"])
            }

            @Test
            func `each nested package has its own README, and a folder without a manifest has none`() {
                let tracked: [Git.Path] = [
                    "README.md", "Package.swift", "example-app/Package.swift", "example-app/README.md",
                    "example-app/NOTES.md", "example-film/README.md",
                ]
                let findings = Rule.Repository.Policy.Prose.findings(in: tracked, repository: .init(owner: "coenttb", name: "example"))
                #expect(findings == ["example-app/NOTES.md", "example-film/README.md"])
            }

            @Test
            func `each nested package carries its own licence documents, and a folder without a manifest carries none`() {
                let tracked: [Git.Path] = [
                    "Package.swift", "example-app/Package.swift", "example-app/LICENSE.md",
                    "example-app/LICENSE-COMMERCIAL.md", "example-app/NOTICE.md", "example-film/LICENSE-COMMERCIAL.md",
                ]
                let findings = Rule.Repository.Policy.Prose.findings(in: tracked, repository: .init(owner: "coenttb", name: "example"))
                #expect(findings == ["example-film/LICENSE-COMMERCIAL.md"])
            }

            @Test
            func `toolchain-issues is exempt: its reproducer folders are the issue record`() {
                let tracked: [Git.Path] = ["README.md", "swift-issue-borrowing-actor-closure/README.md", "Tooling/NOTES.md"]
                let findings = Rule.Repository.Policy.Prose.findings(in: tracked, repository: .init(owner: "rule-codes", name: "toolchain-issues"))
                #expect(findings.isEmpty)
            }

            @Test
            func `a fork kept for upstream pull requests is exempt, and a fork used as a package is not`() {
                let tracked: [Git.Path] = ["README.md", "Documentation/Usage.md", "CHANGELOG.md"]
                let prose = Rule.Repository.Policy.Prose.self
                let pullRequests = prose.findings(in: tracked, repository: .init(owner: "coenttb", name: "swift-package-manager"))
                let package = prose.findings(in: tracked, repository: .init(owner: "rule-codes", name: "sqlite"))
                #expect(pullRequests.isEmpty)
                #expect(package == ["CHANGELOG.md", "Documentation/Usage.md"])
            }
        }
    }
#endif
