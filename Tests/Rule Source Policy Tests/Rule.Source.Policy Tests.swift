#if Command
    import JSON
    import Path
    import Rule
    import Rule_Source_Policy
    import Source_Profile
    import Testing
    import Version

    extension Rule.Source.Policy {
        @Suite
        struct Test {
            @Test
            func `transitional policy requires all three source engines`() {
                let policy = Rule.Source.Policy.current
                #expect(
                    policy.requiredEngines.map(\.token)
                        == ["swift-format", "swiftlint", "swift-linter"]
                )
                #expect(!policy.format.document.contents.isEmpty)
                #expect("\(policy.format.document.path)" == ".swift-format")
                #expect(!policy.format.repair.contents.isEmpty)
                #expect("\(policy.format.repair.path)" == ".swift-format-repair")
                #expect(!policy.lint.document.contents.isEmpty)
                #expect("\(policy.lint.document.path)" == ".swiftlint.yml")
                #expect(policy.lint.rules.count == 111)
                #expect(policy.lint.rules.contains { $0.token == "no_existential_throws" })
                #expect(!policy.lint.rules.contains { $0.token == "custom_rules" })
                #expect(policy.bundles == [.rule, .product])
                for platform in Rule.Source.Policy.Platform.allCases {
                    #expect(
                        policy.engines.filter { $0.platform == platform }.map(\.id.token)
                            == ["swift-format", "swiftlint"]
                    )
                }
                #expect(policy.engines.count == 4)
            }

            @Test(arguments: Rule.Source.Policy.Platform.allCases)
            func `each platform pins swift-format and SwiftLint by a SHA-256 digest`(
                platform: Rule.Source.Policy.Platform
            ) throws {
                let policy = Rule.Source.Policy.current
                for id in policy.requiredEngines where id.token != "swift-linter" {
                    let engine = try #require(policy.engine(id, on: platform))
                    #expect(engine.platform == platform)
                    #expect(engine.executable.digest.hex.utf8.count == 64)
                    #expect(
                        engine.executable.digest.hex.utf8.allSatisfy {
                            ($0 >= 48 && $0 <= 57) || ($0 >= 97 && $0 <= 102)
                        }
                    )
                }
                #expect(policy.engine(.init("no-such-engine"), on: platform) == nil)
            }

            @Test
            func `Linux swift-format is the pinned Swift toolchain's own, found on the machine`() throws {
                let engine = try #require(
                    Rule.Source.Policy.current.engine(.init("swift-format"), on: .linuxX86_64)
                )
                #expect(engine.version == .release(.init(major: 6, minor: 4, patch: 4)))
                #expect(engine.revision == "swift-6.4.4-RELEASE")
                guard case .toolchain(let release, let distribution, let executable) = engine.executable.origin else {
                    Issue.record("Linux swift-format is not the toolchain's")
                    return
                }
                #expect(release == "swift-6.4.4-RELEASE")
                #expect(distribution == "ubuntu24.04")
                #expect(executable == "swift-format")
                #expect(
                    engine.executable.digest
                        == .init("9eb3b9abafdea4d5b0d5f843b5ba0dd78913443eef62ee31052034c472eb90d1")
                )
            }

            @Test
            func `Linux SwiftLint is the same release as macOS, from its Linux archive`() throws {
                let policy = Rule.Source.Policy.current
                let linux = try #require(policy.engine(.init("swiftlint"), on: .linuxX86_64))
                let macOS = try #require(policy.engine(.init("swiftlint"), on: .macOSARM64))
                #expect(linux.version == .release(.init(major: 0, minor: 65, patch: 1)))
                #expect(linux.version == macOS.version)
                #expect(linux.schema == macOS.schema)
                guard case .releaseArchive(let base, let archive, let digest, let member) = linux.executable.origin,
                    case .releaseArchive(let macOSBase, _, _, _) = macOS.executable.origin
                else {
                    Issue.record("SwiftLint is not acquired from a release archive")
                    return
                }
                #expect(base == macOSBase)
                #expect(base.hasSuffix("/0.65.1"))
                #expect(archive == "swiftlint_linux_amd64.zip")
                #expect(member == "swiftlint")
                #expect(digest == .init("caeed6f4a679c35539ffaf124f6c4ab4a8416917f7d8796279dc52b74026059d"))
                #expect(
                    linux.executable.digest
                        == .init("3384e7a44d6f2b6f9820404111e2a777b08ba99de087979ed40f6832efc073f5")
                )
            }

            @Test(arguments: Rule.Source.Policy.Platform.allCases)
            func `the policy pins no linter runner`(
                platform: Rule.Source.Policy.Platform
            ) {
                let policy = Rule.Source.Policy.current
                #expect(policy.engine(.init("swift-linter"), on: platform) == nil)
            }

            @Test
            func `the linter's runtime environment joins its profile without replacing the bundle`() {
                let policy = Rule.Source.Policy.current
                func profile(_ environment: [Swift.String: Swift.String]) -> Rule.Source.Profile {
                    policy.profile(
                        format: (executable: "/swift-format", tool: .init("format-tool"), configuration: "/.swift-format"),
                        lint: (executable: "/swiftlint", tool: .init("swiftlint-tool"), configuration: "/.swiftlint.yml"),
                        linter: (executable: "/swift-linter", tool: .init("linter-tool"), configuration: "/source-linter-profile.json"),
                        bundle: .rule,
                        linterRules: [],
                        linterEnvironment: environment
                    )
                }
                func linter(_ profile: Rule.Source.Profile) -> [Swift.String: Swift.String]? {
                    profile.engines.first { $0.id.token == "swift-linter" }?.environment
                }
                #expect(linter(profile([:])) == ["SWIFT_LINTER_BUNDLE": "rule"])
                #expect(
                    linter(profile(["LD_LIBRARY_PATH": "/toolchain/usr/lib/swift/linux", "SWIFT_LINTER_BUNDLE": "other"]))
                        == ["SWIFT_LINTER_BUNDLE": "rule", "LD_LIBRARY_PATH": "/toolchain/usr/lib/swift/linux"]
                )
                for other in ["swift-format", "swiftlint"] {
                    #expect(
                        profile(["LD_LIBRARY_PATH": "/x"]).engines.first { $0.id.token == other }?.environment == [:]
                    )
                }
            }

            @Test
            func `swift format binds the hosted Xcode version and its digest`() throws {
                let engine = try #require(
                    Rule.Source.Policy.current.engine(.init("swift-format"), on: .macOSARM64)
                )
                #expect(engine.revision == "27B52")
                #expect(engine.toolchain == "Xcode 27.2 (27B52)")
                guard case .xcode(_, let version, _) = engine.executable.origin else {
                    Issue.record("swift-format is not acquired from Xcode")
                    return
                }
                #expect(version == "27.2")
                #expect(
                    engine.executable.digest
                        == .init("475d31f48c068e4ebc05870bc0f1ae7e9bb8cae1520e1053212aa91b8d7b7d34")
                )
            }

            @Test
            func `documentation rules left the swift-format configuration`() {
                let policy = Rule.Source.Policy.current
                for retired in [
                    "AllPublicDeclarationsHaveDocumentation",
                    "BeginDocumentationCommentWithOneLineSummary",
                    "ValidateDocumentationComments",
                ] {
                    #expect(!policy.format.document.contents.contains(retired))
                    #expect(!policy.format.repair.contents.contains(retired))
                }
            }

            @Test
            func `repair configuration enables only format-correctable rules`() throws {
                let policy = Rule.Source.Policy.current
                let measure = try rules(in: policy.format.document.contents)
                let repair = try rules(in: policy.format.repair.contents)
                #expect(Set(measure.keys) == Set(repair.keys))
                for (rule, enabled) in repair where enabled {
                    #expect(measure[rule] == true)
                }
                for lintOnly in ["NeverForceUnwrap", "NeverUseForceTry", "NoBlockComments"] {
                    #expect(measure[lintOnly] == true)
                    #expect(repair[lintOnly] == false)
                }
                for correctable in ["DoNotUseSemicolons", "OrderedImports", "NoAssignmentInExpressions"] {
                    #expect(repair[correctable] == true)
                }
                for judgmentOrDocumentation in [
                    "UseEarlyExits", "UseTripleSlashForDocumentationComments",
                    "AvoidRetroactiveConformances", "NoPlaygroundLiterals",
                ] {
                    #expect(measure[judgmentOrDocumentation] == true)
                    #expect(repair[judgmentOrDocumentation] == false)
                }
                #expect(measure["ReplaceForEachWithForLoop"] == false)
                #expect(repair["ReplaceForEachWithForLoop"] == false)
            }

            @Test
            func `rendered linter profile carries schema two rules without unrelated applicability`() throws {
                let policy = Rule.Source.Policy.current
                let linter = Rule.Source.Engine.ID("swift-linter")
                let rules = [
                    Rule.Source.Check.ID(engine: linter, token: "b rule"),
                    Rule.Source.Check.ID(engine: linter, token: "a rule"),
                ]
                let artifact = policy.linter(bundle: .rule, rules: rules)
                let document = try JSON.parse(artifact.contents)
                let object = try #require(document.dictionary)
                #expect(try Swift.Int(json: #require(object["schema"])) == 2)
                #expect(try Swift.String(json: #require(object["bundle"])) == "rule")
                let rendered = try [Swift.String](json: #require(object["rules"]))
                #expect(rendered == ["a rule", "b rule"])
                #expect(try [JSON](json: #require(object["applicability"])).isEmpty)
            }

            @Test
            func `compound identifier profile carries exact externally standardized target identity`() throws {
                let policy = Rule.Source.Policy.current
                let linter = Rule.Source.Engine.ID("swift-linter")
                let rules = [Rule.Source.Check.ID(engine: linter, token: "compound identifier")]
                let artifact = policy.linter(bundle: .rule, rules: rules)
                let document = try JSON.parse(artifact.contents)
                let object = try #require(document.dictionary)
                let applications = try [JSON](json: #require(object["applicability"]))
                let application = try #require(applications.first?.dictionary)
                #expect(try Swift.String(json: #require(application["rule"])) == "compound identifier")
                let targets = try [JSON](json: #require(application["excludedTargets"]))
                let identities = try targets.map { try Swift.String(json: #require($0.dictionary?["identity"])) }
                #expect(identities == ["ASCII", "CSS", "CSS HTML Render", "HTML Render"])
                let target = try #require(targets.first?.dictionary)
                #expect(try Swift.String(json: #require(target["sourceRoot"])) == "Sources/ASCII/")
            }

            @Test
            func `profile binds tool configuration and exact rules`() {
                let policy = Rule.Source.Policy.current
                let linter = Rule.Source.Engine.ID("swift-linter")
                let rules = [Rule.Source.Check.ID(engine: linter, token: "rule")]
                let profile = policy.profile(
                    format: (executable: "/swift-format", tool: .init("format-tool"), configuration: "/.swift-format"),
                    lint: (executable: "/swiftlint", tool: .init("swiftlint-tool"), configuration: "/.swiftlint.yml"),
                    linter: (executable: "/swift-linter", tool: .init("linter-tool"), configuration: "/source-linter-profile.json"),
                    bundle: .rule,
                    linterRules: rules
                )
                #expect(
                    profile.engines.map(\.id.token).sorted()
                        == ["swift-format", "swift-linter", "swiftlint"]
                )
                func engine(_ token: String) -> Rule.Source.Profile.Engine? {
                    profile.engines.first { $0.id.token == token }
                }
                #expect(engine("swift-format")?.rules.map(\.token) == ["format"])
                #expect(engine("swiftlint")?.rules == policy.lint.rules)
                #expect(engine("swift-linter")?.rules == rules)
                #expect(
                    profile.digest
                        == policy.profile(
                            format: (executable: "/swift-format", tool: .init("format-tool"), configuration: "/.swift-format"),
                            lint: (executable: "/swiftlint", tool: .init("swiftlint-tool"), configuration: "/.swiftlint.yml"),
                            linter: (executable: "/swift-linter", tool: .init("linter-tool"), configuration: "/source-linter-profile.json"),
                            bundle: .rule,
                            linterRules: rules
                        ).digest
                )
            }

            @Test
            func `repair profile binds the repair-scoped configuration`() {
                let policy = Rule.Source.Policy.current
                let linter = Rule.Source.Engine.ID("swift-linter")
                let rules = [Rule.Source.Check.ID(engine: linter, token: "rule")]
                func profile(repair: Bool) -> Rule.Source.Profile {
                    policy.profile(
                        format: (executable: "/swift-format", tool: .init("format-tool"), configuration: "/.swift-format"),
                        lint: (executable: "/swiftlint", tool: .init("swiftlint-tool"), configuration: "/.swiftlint.yml"),
                        linter: (executable: "/swift-linter", tool: .init("linter-tool"), configuration: "/source-linter-profile.json"),
                        bundle: .rule,
                        linterRules: rules,
                        repair: repair
                    )
                }
                func format(_ profile: Rule.Source.Profile) -> Rule.Source.Profile.Engine? {
                    profile.engines.first { $0.id.token == "swift-format" }
                }
                #expect(
                    format(profile(repair: false))?.configuration.digest == policy.format.document.digest
                )
                #expect(
                    format(profile(repair: true))?.configuration.digest == policy.format.repair.digest
                )
                #expect(profile(repair: false).digest != profile(repair: true).digest)
            }

            private func rules(
                in configuration: Swift.String
            ) throws -> [Swift.String: Swift.Bool] {
                let document = try JSON.parse(configuration)
                let object = try #require(document.dictionary)
                let rules = try #require(object["rules"]).dictionary
                var decoded: [Swift.String: Swift.Bool] = [:]
                for (name, value) in try #require(rules) {
                    decoded[name] = try Swift.Bool(json: value)
                }
                return decoded
            }
        }
    }
#endif
