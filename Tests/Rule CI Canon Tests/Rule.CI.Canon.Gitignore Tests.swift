#if Command
    import Git
    import Rule
    import Tagged
    import Testing

    @testable import Rule_CI_Canon

    extension Rule.CI.Canon.Gitignore {
        @Suite
        struct Test {
            static let terminator = Rule.CI.Canon.Gitignore.terminator
            static let canon =
                "# CANONICAL\n/*\n!/Sources/\n"
                + Rule.CI.Canon.Gitignore.Capability.block
                + "\(terminator)\n"

            @Suite
            struct Unit {
                @Test func `the generated marker is recognized`() {
                    let file = Rule.CI.Canon.Gitignore(Rule.CI.Canon.Gitignore.Test.canon)
                    #expect(file.isGenerated)
                    #expect(file.generatedPrefix == Rule.CI.Canon.Gitignore.Test.canon)
                }

                @Test func `a pre canonical file has no generated marker`() {
                    let file = Rule.CI.Canon.Gitignore(".build/\n")
                    #expect(!file.isGenerated)
                    #expect(file.generatedPrefix == nil)
                }

                @Test func `rendering over a canonical file replaces the complete policy`() throws {
                    let existing = Rule.CI.Canon.Gitignore(
                        "# OLD\n\(Rule.CI.Canon.Gitignore.terminator)\nown/\n"
                    )
                    let rendered = try Rule.CI.Canon.Gitignore.Render(
                        canon: .init(Rule.CI.Canon.Gitignore.Test.canon)
                    )(over: existing)
                    #expect(rendered == Rule.CI.Canon.Gitignore.Test.canon)
                }

                @Test func `rendering over no file emits canon whole`() throws {
                    let canon = Rule.CI.Canon.Gitignore.Test.canon
                    let rendered = try Rule.CI.Canon.Gitignore.Render(
                        canon: .init(canon)
                    )(over: nil)
                    #expect(rendered == canon)
                }

                @Test func `rendering is idempotent`() throws {
                    let render = try Rule.CI.Canon.Gitignore.Render(
                        canon: .init(Rule.CI.Canon.Gitignore.Test.canon)
                    )
                    let once = render(over: nil)
                    let twice = render(over: .init(once))
                    #expect(once == twice)
                }

                @Test func `a Windows text checkout retains its closed admissions`() throws {
                    var canon = ""
                    for character in Rule.CI.Canon.Gitignore.Test.canon {
                        if character == "\n" { canon.append("\r") }
                        canon.append(character)
                    }
                    let rendered = try Rule.CI.Canon.Gitignore.Render(
                        canon: .init(canon)
                    )(over: nil)
                    #expect(rendered == canon)
                }
            }

            typealias Class = Rule.CI.Canon.Gitignore.Class

            @Test func `every class names its own canon document`() {
                #expect(Class.package.canonPath == "canon/gitignore-package.txt")
                for `class` in Class.allCases {
                    #expect(`class`.canonPath == "canon/gitignore-\(`class`.rawValue).txt")
                }
            }

            @Test func `classification authority order is assignment, org, manifest`() {
                #expect(Class.of(repository: .init(owner: "rule-codes", name: "rule"), manifest: nil) == .rule)
                #expect(Class.of(repository: .init(owner: "rule-codes", name: ".github"), manifest: nil) == .profile)
                #expect(Class.of(repository: .init(owner: "rule-codes", name: "x"), manifest: "…") == .package)
                #expect(Class.of(repository: .init(owner: "rule-codes", name: "x"), manifest: nil) == .scaffold)
                #expect(Class.of(repository: .init(owner: "rule-forks", name: "x"), manifest: "…") == .fork)
                #expect(
                    Class.of(
                        repository: .init(owner: "rule-codes", name: "x"),
                        manifest: #".executableTarget(name: "SVG Generator")"#
                    ) == .generator
                )
            }

            @Test func `only the legal texts and the reproducers are assigned by name`() {
                #expect(
                    Class.assignments == [
                        .init(owner: "rule-law", name: "legal"): .legal,
                        .init(owner: "rule-codes", name: "toolchain-issues"): .reproducers,
                    ]
                )
                #expect(Class.of(repository: .init(owner: "rule-law", name: "legal"), manifest: nil) == .legal)
                #expect(Class.of(repository: .init(owner: "rule-codes", name: "toolchain-issues"), manifest: "…") == .reproducers)
            }

            @Test func `a repository without a manifest may have its class by the convention of its name`() {
                #expect(Class.of(repository: .init(owner: "a", name: "dotfiles"), manifest: nil) == .dotfiles)
                #expect(Class.of(repository: .init(owner: "a", name: "skills"), manifest: nil) == .skills)
                #expect(Class.of(repository: .init(owner: "a", name: "Skills"), manifest: nil) == .skills)
                #expect(Class.of(repository: .init(owner: "a", name: "homebrew-tap"), manifest: nil) == .tap)
                #expect(Class.of(repository: .init(owner: "a", name: "skills"), manifest: "…") == .package)
            }

            @Test(arguments: ["coenttb", "rule-codes", "rule-law", "rule-works", "rule-interfaces"])
            func `an account's repository of GitHub files has the profile class`(_ owner: Swift.String) {
                #expect(Class.of(repository: .init(owner: owner, name: ".github"), manifest: nil) == .profile)
            }

            @Suite
            struct `Edge Case` {
                @Test func `a pre canonical file is replaced rather than preserved as a tail`() throws {
                    let rendered = try Rule.CI.Canon.Gitignore.Render(
                        canon: .init(Rule.CI.Canon.Gitignore.Test.canon)
                    )(over: .init("\n\nlegacy/\n"))
                    #expect(rendered == Rule.CI.Canon.Gitignore.Test.canon)
                }

                @Test func `a file ending at the terminator is generated`() {
                    let file = Rule.CI.Canon.Gitignore(
                        "/*\n\(Rule.CI.Canon.Gitignore.terminator)"
                    )
                    #expect(file.isGenerated)
                    #expect(file.generatedPrefix?.hasSuffix("\n") == true)
                }

                @Test func `canon without a terminator is refused, not reported`() {
                    #expect(
                        throws: Rule.CI.Canon.Gitignore.Render.Error
                            .terminatorAbsent
                    ) {
                        try Rule.CI.Canon.Gitignore.Render(canon: .init("/*\n"))
                    }
                }
            }

            @Test func `the policy vocabulary is closed at three capabilities`() {
                typealias Capability = Rule.CI.Canon.Gitignore.Capability
                #expect(
                    Capability.allCases.map(\.rawValue) == [
                        "benchmark baseline", "snapshot baseline", "fixture provenance manifest",
                    ]
                )
                #expect(
                    Capability.allCases.map(\.admission) == [
                        "!**/.benchmarks/", "!**/.snapshots/", "!**/Fixtures/MANIFEST.md",
                    ]
                )
            }

            @Test func `nested package policy is exact`() {
                #expect(
                    Rule.CI.Canon.Gitignore.Nested.roots == ["Tests", "Benchmarks"]
                )
                #expect(
                    Rule.CI.Canon.Gitignore.Nested.text
                        == ".build/\n.swiftpm/\n.benchmarks/\n"
                )
                #expect(
                    Rule.CI.Canon.Gitignore.Nested.policies(
                        declarations: ["Tests/Package.swift"]
                    ) == ["Tests/.gitignore": ".build/\n.swiftpm/\n.benchmarks/\n"]
                )
            }
        }
    }
#endif
