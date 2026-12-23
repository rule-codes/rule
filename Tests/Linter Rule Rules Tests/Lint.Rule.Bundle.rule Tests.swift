#if Command
    import Lint
    import Lint_Place
    import Lint_Rule
    import Lint_Rule_Test_Support
    import Rule
    import SwiftParser
    import Testing

    @testable import Linter_Rule_Rules
    @testable import Rule_Linter_Rule_Manifest

    private let allDeclaredRuleIDs: Swift::Set<Swift::String> = [
        "append loop without reserve",
        "carrier column bound",
        "clone-less box",
        "standard name",
        "standard type path",
        "array of literal count",
        "array of utf8 view",
        "sort then extreme",
        "split then pick",
        "actor call in loop",
        "transform then join",
        "transform then reduce",
        "ad hoc box class",
        "architecture foundation type",
        "architecture namespace shape",
        "associated type shadows namespace",
        "bare string dependency",
        "benchmark timed required",
        "binary serializable rawvalue uint8",
        "binary serializable uint8 witness",
        "bitpattern rawvalue chain",
        "bool public parameter",
        "bounded index static capacity",
        "byte conforms to arithmetic protocol",
        "c library selection",
        "c type in public api",
        "callback result over throws thunk",
        "canimport conditional",
        "chained rawvalue access",
        "closure typed throws annotation",
        "compound identifier",
        "concept parallel",
        "raw concept",
        "manifest naming grammar",
        "macro expansion short name",
        "path dependency",
        "foreign package",
        "agpl license",
        "commercial license",
        "type name capital",
        "canonical settings tail",
        "declarative manifest",
        "statement where expression fits",
        "existential parameter",
        "platform floor",
        "top level type owner",
        "claimed path owner",
        "duplicate type path",
        "capability before noun",
        "libc import in composition",
        "unnamed product trait",
        "nested library package", "fleet word", "repository name", "file kind", "package cycle",
        "no primary target",
        "product name",
        "dependencies import",
        "stratum target",
        "empty target",
        "trait consistency",
        "module selector spelling",
        "ascii identifier",
        "exported import",
        "exported target",
        "contract home",
        "comment in source",
        "empty source file",
        "unsafe pointer in public signature",
        "fatal error outside tests",
        "task sleep",
        "lock value escape",
        "legacy lock",
        "nonstandard lock",
        "lock without reason",
        "detached task",
        "discarded task",
        "unchecked sendable without reason",
        "unconditional unchecked sendable",
        "isolation assumption",
        "retained self in task loop",
        "state split across await",
        "default isolation",
        "unchecked try outside tests",
        "test target naming",
        "default trait",
        "path name grammar",
        "compound platform namespace root",
        "compound suite name",
        "compound type name",
        "configuration before content",
        "count minus one",
        "counter loop iteration",
        "scan in loop",
        "standard sequence forEach",
        "dead case per platform",
        "diagnostic message format",
        "do throws for typed catch",
        "do throws for typed catch with throw",
        "extension file naming",
        "field copies",
        "file name nested path",
        "windows path name",
        "bare file name",
        "foundation import",
        "foundation integration leaf target",
        "forbidden license header",
        "hoisted error in public throws",
        "hoisted protocol alias",
        "int public parameter",
        "intermediate binding then return",
        "lifecycle order",
        "lifecycle typealias review",
        "minimal type body",
        "namespace adoption typealias",
        "nested tag",
        "nonisolated unsafe without invariant",
        "optimize suppression attribute",
        "optionset shell pattern",
        "parameter position",
        "package policy revision 1",
        "performance suite serialized",
        "phantom generic error in typed throws",
        "phantom suppression",
        "platform layer import",
        "platform namespace",
        "platform one system",
        "platform standard name",
        "pointer advanced by",
        "property named flags",
        "protocol sentinel under generic front door",
        "raw value access",
        "redundant prefix",
        "result wrapper for rethrows shim",
        "single type namespace",
        "single type per file",
        "sli literal",
        "stdlib forwarder outside sli",
        "string utf8 scanning",
        "suite categories",
        "swift protocol qualification",
        "tag suffix",
        "tagged extension public init",
        "tagged unchecked with typed alternative",
        "test display name string",
        "test file suffix",
        "test function naming",
        "throwing wrapper init",
        "try optional",
        "type transform placement",
        "uint8 ascii extension",
        "uint8 conforms to byte protocol",
        "uint8 forwarder missing disfavored",
        "unchecked call site",
        "unchecked sendable revalidation anchor",
        "unchecked test",
        "unification typealias",
        "unknown default",
        "unlabeled lifecycle closure",
        "unsafe assignment granularity",
        "untimed test",
        "suite per file",
        "test file source",
        "testable import",
        "unfailing test",
        "ambient input",
        "test run trait",
        "recorded reference",
        "partial rendering",
        "untyped throws",
        "variable named impl",
        "wrapper backing exposed",
        "forwarder",
        "hoisted name underscore",
        "xctest case",
        "xctest import",
        "xcuitest reference",
        "zero or one literal",
        "target import edge",
        "for loop in result builder",
        "unsafe storage visibility",
        "suppression reason required",
        "platform framework import",
        "test support dependency",
        "target kind",
        "unused package dependency",
        "unimported product",
        "trait conditional product dependency",
        "raw html tag element",
    ]

    private let deliberateExclusions: Swift::Set<Swift::String> = [
        "benchmark timed required",
        "suite categories",
        "forbidden license header",
        "parameter position",
        "phantom generic error in typed throws",
    ]

    extension Lint.Rule.Bundle {
        @Suite
        struct Test {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    private func ruleContributedEnabledIDs() -> Swift::Set<Swift::String> {
        let universalIDs = Swift::Set(Lint.Rule.Bundle.universal.map(\.rule.id.underlying))
        let enabledIDs = Swift::Set(
            Lint.Rule.Bundle.rule
                .filter { $0.mode == .enabled }
                .map(\.rule.id.underlying)
        )
        return enabledIDs.subtracting(universalIDs)
    }

    extension Lint.Rule.Bundle.Test.Unit {
        @Test
        func `every declared rule is either enabled in the bundle or a deliberate exclusion`() {
            let accountedFor = ruleContributedEnabledIDs().union(deliberateExclusions)
            let missing = allDeclaredRuleIDs.subtracting(accountedFor)
            #expect(
                missing.isEmpty,
                "Declared rule(s) neither enabled in Lint.Rule.Bundle.rule nor listed as a deliberate exclusion — update the master list in this test if this is a new rule, or enable/exclude it in the bundle: \(missing.sorted())"
            )
        }

        @Test
        func `every id this test tracks is actually declared by some rule in the package`() {
            let accountedFor = ruleContributedEnabledIDs().union(deliberateExclusions)
            let extra = accountedFor.subtracting(allDeclaredRuleIDs)
            #expect(
                extra.isEmpty,
                "Bundle enables (or this test excludes) id(s) not in the master list — the master list is stale: \(extra.sorted())"
            )
        }

        @Test
        func `deliberate exclusions are absent from the enabled bundle`() {
            let enabledIDs = ruleContributedEnabledIDs()
            for excluded in deliberateExclusions {
                #expect(
                    !enabledIDs.contains(excluded),
                    "'\(excluded)' is documented as a deliberate exclusion but is enabled in the bundle — either the exclusion has been lifted (update this test) or it was re-enabled by accident before its stated condition was met."
                )
            }
        }
    }

    extension Lint.Rule.Bundle.Test.Unit {
        @Test
        func `rule bundle rule ids are unique`() {
            let ids = Lint.Rule.Bundle.rule.map(\.rule.id.underlying)
            let unique = Swift::Set(ids)
            #expect(
                ids.count == unique.count,
                "Duplicate rule id(s) in Lint.Rule.Bundle.rule — consumers write these ids in suppression directives and configuration; a collision is silently ambiguous."
            )
        }

        @Test
        func `rule-declared ids do not collide with the universal-tier bundle`() {
            let universalIDs = Swift::Set(Lint.Rule.Bundle.universal.map(\.rule.id.underlying))
            let collisions = allDeclaredRuleIDs.intersection(universalIDs)
            #expect(
                collisions.isEmpty,
                "Rule-tier id(s) collide with the universal tier — an upstream rename could produce this without either side's own test suite noticing: \(collisions.sorted())"
            )
        }
    }

    extension Lint.Rule.Bundle.Test.Unit {
        @Test
        func `every control declares the applicability its rule observes`() {
            for entry in Lint.Rule.Bundle.rule {
                for control in entry.rule.controls {
                    let observation = entry.rule.observe(
                        Lint.Source.parsed(
                            from: control.source,
                            file: Lint.Source.Name(control.path.underlying),
                            types: Lint.Brand.types(in: Parser.parse(source: control.source)),
                            index: Lint.Source.Index(control: control)
                        ),
                        .warning
                    )
                    #expect(
                        observation.applicability == control.applicability,
                        "\(entry.rule.id.underlying): control \(control.id.underlying) declares \(control.applicability), the rule observes \(observation.applicability)"
                    )
                }
            }
        }

        @Test
        func `every applicable control yields its declared finding count`() {
            for entry in Lint.Rule.Bundle.rule {
                for control in entry.rule.controls where control.applicability == .applicable {
                    let observation = entry.rule.observe(
                        Lint.Source.parsed(
                            from: control.source,
                            file: Lint.Source.Name(control.path.underlying),
                            types: Lint.Brand.types(in: Parser.parse(source: control.source)),
                            index: Lint.Source.Index(control: control)
                        ),
                        .warning
                    )
                    #expect(
                        observation.findings.count == control.expectation.count,
                        "\(entry.rule.id.underlying): control \(control.id.underlying) expects \(control.expectation.count) findings, the rule observes \(observation.findings.count)"
                    )
                }
            }
        }
    }

    extension Lint.Rule.Bundle.Test {

        static func effectiveSeverity(of id: Swift::String) -> Diagnostic.Severity? {
            Lint.Rule.Bundle.rule
                .first { $0.rule.id.underlying == id }
                .map { $0.severity ?? $0.rule.severity.default }
        }
    }

    extension Lint.Rule.Bundle.Test.Unit {
        @Test(arguments: [
            "architecture namespace shape",
            "binary serializable uint8 witness",
            "borrowing self short circuit",
            "default trait",
            "hoisted protocol alias",
            "mock factory zero collision",
            "nested tag",
            "uint8 ascii extension",
            "byte conforms to arithmetic protocol",
            "convention c representability",
            "dead case per platform",
            "platform layer import",
            "sendable struct with class member",
            "suppression reason required",
            "test file suffix",
            "typed throws cannot use self error",
            "uint8 conforms to byte protocol",
            "uint8 forwarder missing disfavored",
            "unchecked sendable revalidation anchor",
            "wrapper backing exposed",
            "agpl license",
            "xctest import",
            "xctest case",
        ])
        func `rules graduated after two clean fleet measurements are errors`(id: Swift::String) {
            #expect(Lint.Rule.Bundle.Test.effectiveSeverity(of: id) == .error)
        }

        @Test(arguments: ["raw value access", "string utf8 scanning", "unchecked call site"])
        func `rules whose findings the code meets are errors`(id: Swift::String) {
            #expect(Lint.Rule.Bundle.Test.effectiveSeverity(of: id) == .error)
        }

        @Test
        func `foreign package is an error`() {
            #expect(Lint.Rule.Bundle.Test.effectiveSeverity(of: "foreign package") == .error)
        }

        @Test
        func `lifecycle typealias review stays a note`() {
            #expect(Lint.Rule.Bundle.Test.effectiveSeverity(of: "lifecycle typealias review") == .note)
        }
    }

    extension Lint.Source.Index {
        fileprivate init(control: Lint.Rule.Control) {
            self = control.index(tree: Parser.parse(source: control.source), parse: { Parser.parse(source: $0) })
        }
    }

    extension Lint.Rule.Bundle.Test {
    }

    extension Lint.Rule.Bundle.Test.Unit {
        @Test(arguments: [
            "zero or one literal",
            "count minus one",
            "string utf8 scanning",
            "for loop in result builder",
            "compound identifier",
            "optimize suppression attribute",
            "bitpattern rawvalue chain",
            "chained rawvalue access",
            "raw value access",
            "unchecked call site",
        ])
        func `a rule that documents disable next sanctions it`(id: Swift::String) {
            let rule = Lint.Rule.Bundle.rule.first { $0.rule.id.underlying == id }?.rule
            #expect(rule?.suppression.sanctions(.next) == true, "\(id)")
        }

        @Test
        func `every rule of the bundle whose message advertises disable next sanctions it`() {
            for entry in Lint.Rule.Bundle.rule where allDeclaredRuleIDs.contains(entry.rule.id.underlying) {
                for control in entry.rule.controls where control.applicability == .applicable {
                    let observation = entry.rule.observe(
                        Lint.Source.parsed(
                            from: control.source,
                            file: Lint.Source.Name(control.path.underlying),
                            types: Lint.Brand.types(in: Parser.parse(source: control.source)),
                            index: Lint.Source.Index(control: control)
                        ),
                        .warning
                    )
                    let directive = "swift-linter:disable:next \(entry.rule.id.underlying)"
                    guard observation.findings.contains(where: { $0.message.contains(directive) }) else { continue }
                    #expect(
                        entry.rule.suppression.sanctions(.next),
                        "\(entry.rule.id.underlying): its message tells the author to write swift-linter:disable:next, which the rule does not sanction"
                    )
                }
            }
        }
    }

    extension Lint.Rule.Bundle.Test {
        static func located(_ id: Swift::String, standing: Rule.Repository.Standing) -> Lint.Rule? {
            Lint.Rule.Bundle.rule.located(in: nil, standing: standing).first { $0.rule.id.underlying == id }?.rule
        }

        static let manifest = """
            let package = Package(
                name: "Fixture",
                traits: [
                    .trait(name: "Parser"),
                    .default(enabledTraits: ["Parser"]),
                ]
            )
            """
    }

    extension Lint.Rule.Bundle.Test.Unit {
        @Test
        func `xctest import takes a next-line directive in a fork only`() {
            let fork = Lint.Rule.Bundle.Test.located("xctest import", standing: .init(kind: "fork"))
            let product = Lint.Rule.Bundle.Test.located("xctest import", standing: .init(kind: "product"))
            #expect(fork?.suppression.sanctions(.next) == true)
            #expect(fork?.suppression.sanctions(.line) == false)
            #expect(product?.suppression.sanctions(.next) == false)
            #expect(product?.suppression.sanctions(.line) == false)
        }

        @Test
        func `a fork that declares its upstream's default traits gets no default trait finding`() {
            let parsed = Lint.Source.parsed(from: Lint.Rule.Bundle.Test.manifest, file: "Package.swift")
            let fork = Lint.Rule.Bundle.Test.located("default trait", standing: .init(kind: "fork", defaults: ["Parser"]))
            #expect(fork?.observe(parsed, .error).findings.isEmpty == true)
        }

        @Test
        func `default trait still holds a fork whose upstream declares other defaults, or none`() {
            let parsed = Lint.Source.parsed(from: Lint.Rule.Bundle.Test.manifest, file: "Package.swift")
            let other = Lint.Rule.Bundle.Test.located("default trait", standing: .init(kind: "fork", defaults: ["Printer"]))
            let unknown = Lint.Rule.Bundle.Test.located("default trait", standing: .init(kind: "fork"))
            let product = Lint.Rule.Bundle.Test.located("default trait", standing: .init(kind: "product", defaults: ["Parser"]))
            #expect(other?.observe(parsed, .error).findings.count == 1)
            #expect(unknown?.observe(parsed, .error).findings.count == 1)
            #expect(product?.observe(parsed, .error).findings.count == 1)
        }
    }

    extension Lint.Rule.Bundle.Test.Unit {
        @Test
        func `comment in source in a fork yields the finding count of each control`() {
            let fork = Lint.Rule.Bundle.Test.located("comment in source", standing: .init(kind: "fork"))
            #expect(fork?.controls.contains { $0.id.underlying == "comment in source in fork upstream licence header" } == true)
            for control in fork?.controls ?? [] where control.applicability == .applicable {
                let parsed = Lint.Source.parsed(from: control.source, file: Lint.Source.Name(control.path.underlying))
                #expect(
                    fork?.observe(parsed, .error).findings.count == control.expectation.count,
                    "control \(control.id.underlying)"
                )
            }
        }

        @Test
        func `a licence header is a comment in source outside forks`() {
            let source = "// Copyright (c) 2019 Example\n// Licensed under Apache License v2.0\n\nstruct Value {}"
            let parsed = Lint.Source.parsed(from: source, file: "Sources/Fork Core/Value.swift")
            let fork = Lint.Rule.Bundle.Test.located("comment in source", standing: .init(kind: "fork"))
            let composition = Lint.Rule.Bundle.Test.located("comment in source", standing: .init(kind: "composition"))
            #expect(fork?.observe(parsed, .error).findings.isEmpty == true)
            #expect(composition?.observe(parsed, .error).findings.count == 2)
        }

        @Test
        func `foreign package holds a repository of rule-codes only`() {
            let source =
                "let package = Package(name: \"Fixture\", dependencies: ["
                + ".package(url: \"https://github.com/swiftlang/swift-syntax.git\", \"604.0.0\"..<\"605.0.0\"), "
                + ".package(url: \"https://github.com/pointfreeco/swift-dependencies.git\", from: \"1.0.0\")])"
            let parsed = Lint.Source.parsed(from: source, file: "Package.swift")
            let codes = Lint.Rule.Bundle.rule.located(in: Rule.Repository.Coordinate(name: "rule"), standing: .init(kind: "composition"))
                .first { $0.rule.id.underlying == "foreign package" }?.rule
            let fork = Lint.Rule.Bundle.Test.located("foreign package", standing: .init(kind: "fork"))
            let unknown = Lint.Rule.Bundle.Test.located("foreign package", standing: .init(kind: "product"))
            #expect(codes?.observe(parsed, .error).findings.count == 1)
            #expect(fork?.observe(parsed, .error).findings.isEmpty == true)
            #expect(unknown?.observe(parsed, .error).findings.isEmpty == true)
        }
    }

    extension Lint.Rule.Bundle.Test.Unit {
        @Test
        func `a fork does not apply the rules its upstream's surface breaks`() {
            let fork = Lint.Rule.Bundle.rule.located(in: nil, standing: .init(kind: "fork"))
            let composition = Lint.Rule.Bundle.rule.located(in: nil, standing: .init(kind: "composition"))
            for id in Lint.Rule.Bundle.surface {
                let inFork = fork.first { $0.rule.id == id }?.rule
                let outside = composition.first { $0.rule.id == id }?.rule
                #expect(inFork?.controls.allSatisfy { $0.applicability == .inapplicable } == true, "\(id.underlying)")
                #expect(outside?.controls.contains { $0.id.underlying.hasSuffix(" in a fork") } == false, "\(id.underlying)")
            }
        }

        @Test
        func `a fork keeps the upstream's type names and its own code keeps every other rule`() {
            let parsed = Lint.Source.parsed(
                from: "public struct TestScheduler {}\n",
                file: "Sources/CombineSchedulers/TestScheduler.swift"
            )
            let fork = Lint.Rule.Bundle.Test.located("compound type name", standing: .init(kind: "fork"))
            let composition = Lint.Rule.Bundle.Test.located("compound type name", standing: .init(kind: "composition"))
            #expect(fork?.observe(parsed, .error).findings.isEmpty == true)
            #expect(composition?.observe(parsed, .error).findings.isEmpty == false)
            let kept = Lint.Rule.Bundle.rule.located(in: nil, standing: .init(kind: "fork"))
                .filter { !Lint.Rule.Bundle.surface.contains($0.rule.id) }
            #expect(kept.contains { $0.rule.id.underlying == "untyped throws" })
            #expect(kept.contains { $0.rule.id.underlying == "minimal type body" })
        }

        @Test
        func `a fork reads its upstream's test settings loop beside the fleet's`() {
            let source =
                "let package = Package(name: \"Fixture\")\n\n" + manifestCanonicalSettingsTailFork + "\n"
                + "for target in package.targets where target.type == .test {\n"
                + "    target.swiftSettings = (target.swiftSettings ?? []) + [.enableUpcomingFeature(\"ExistentialAny\")]\n"
                + "}\n"
            let parsed = Lint.Source.parsed(from: source, file: "Package.swift")
            let fork = Lint.Rule.Bundle.Test.located("canonical settings tail", standing: .init(kind: "fork"))
            let composition = Lint.Rule.Bundle.Test.located("canonical settings tail", standing: .init(kind: "composition"))
            #expect(fork?.observe(parsed, .warning).findings.isEmpty == true)
            #expect(composition?.observe(parsed, .warning).findings.count == 1)
        }
    }
#endif
