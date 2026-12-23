#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite
        struct `unification typealias Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`unification typealias Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`unification typealias`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`unification typealias Tests`.Unit {
        @Test
        func `rename-bridge typealias is flagged`() {
            let source = """
                public typealias SourceLocation = Text.Location
                """
            let findings = `Lint.Rule Tests`.`unification typealias Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "unification typealias")
            }
        }
    }

    extension `Lint.Rule Tests`.`unification typealias Tests`.`Edge Case` {
        @Test(arguments: [
            ("sRGB", "SRGB"),
            ("SRGB", "sRGB"),
            ("srgb", "SRGB"),
            ("sRGB", "Srgb"),
            ("event", "Event"),
            ("URL", "Url"),
            ("évent", "Évent"),
            ("`sRGB`", "SRGB"),
            ("sRGB", "`SRGB`"),
        ])
        func `case-only leaf spellings preserve the domain name`(alias: String, leaf: String) {
            let findings = `Lint.Rule Tests`.`unification typealias Tests`.findings(
                in: "public typealias \(alias) = Domain.Nested.\(leaf)"
            )
            #expect(findings.isEmpty)
        }

        @Test(arguments: [
            ("sRGB", "SRGBA"),
            ("SR_GB", "SRGB"),
            ("_SRGB", "SRGB"),
            ("évent", "Event"),
            ("`sRGB`", "SRGBA"),
        ])
        func `different leaf names remain rename bridges`(alias: String, leaf: String) {
            let findings = `Lint.Rule Tests`.`unification typealias Tests`.findings(
                in: "public typealias \(alias) = Domain.Nested.\(leaf)"
            )
            #expect(findings.count == 1)
            #expect(findings.allSatisfy { $0.identifier == "unification typealias" })
        }

        @Test(arguments: [
            "public typealias PDF = ISO.`32000`",
            "typealias HTTP = IETF.RFC.`9110`",
            "public typealias sRGB = IEC.`61966`.`2`.`1`",
        ])
        func `a file-scope alias naming a standard's designation is NOT flagged`(source: String) {
            #expect(`Lint.Rule Tests`.`unification typealias Tests`.findings(in: source).isEmpty)
        }

        @Test(arguments: [
            "extension Sample { public typealias PDF = ISO.`32000` }",
            "public typealias Page = ISO.`32000`.Viewer",
        ])
        func `a nested designation alias or a named leaf IS flagged`(source: String) {
            #expect(`Lint.Rule Tests`.`unification typealias Tests`.findings(in: source).count == 1)
        }

        @Test
        func `same-leaf typealias is NOT flagged`() {
            let source = """
                public typealias Event = Kernel.Event
                """
            let findings = `Lint.Rule Tests`.`unification typealias Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `generic instantiation typealias is NOT flagged`() {
            let source = """
                public typealias IntArray = Array<Int>
                """
            let findings = `Lint.Rule Tests`.`unification typealias Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `non-member-type RHS is NOT flagged`() {
            let source = """
                public typealias Counter = Int
                """
            let findings = `Lint.Rule Tests`.`unification typealias Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Swift stdlib bridge is NOT flagged`() {
            let source = """
                extension Equation {
                    public typealias `Protocol` = Swift.Equatable
                }
                """
            let findings = `Lint.Rule Tests`.`unification typealias Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `alias to a type of another toolchain module is NOT flagged`() {
            let source = """
                public typealias Lock = Synchronization.Mutex
                """
            let findings = `Lint.Rule Tests`.`unification typealias Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Swift Hashable stdlib bridge is NOT flagged`() {
            let source = """
                extension Hash {
                    public typealias `Protocol` = Swift.Hashable
                }
                """
            let findings = `Lint.Rule Tests`.`unification typealias Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `non-Swift base namespace bridge IS flagged`() {
            let source = """
                public typealias SourceLocation = Text.Location
                """
            let findings = `Lint.Rule Tests`.`unification typealias Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `associatedtype satisfier in conforming extension is NOT flagged`() {
            let source = """
                extension Unicode.Scalar: Carrier.`Protocol` {
                    public typealias Underlying = Unicode.Scalar
                }
                """
            let findings = `Lint.Rule Tests`.`unification typealias Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `rename bridge in plain extension IS still flagged`() {
            let source = """
                extension Tagged {
                    public typealias SourceLocation = Text.Location
                }
                """
            let findings = `Lint.Rule Tests`.`unification typealias Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`unification typealias Tests`.`Edge Case` {
        @Test
        func `a typealias on a type conforming to a protocol declared elsewhere may be its witness`() {
            let source = """
                enum Key: Dependencies.Dependency.Key {}
                extension Key { typealias Value = Agent.Sessions }
                """
            #expect(`Lint.Rule Tests`.`unification typealias Tests`.findings(in: source).isEmpty)
        }

        @Test
        func `a nested type conforming to a protocol declared elsewhere may witness it too`() {
            let source = """
                extension Agent.Sessions { enum Dependency: Dependencies::Dependency.Key {} }
                extension Agent.Sessions.Dependency { typealias Value = Agent.Sessions }
                """
            #expect(`Lint.Rule Tests`.`unification typealias Tests`.findings(in: source).isEmpty)
        }

        @Test
        func `conforming only to standard protocols without associated types leaves a rename bridge flagged`() {
            let source = """
                struct Sample: Sendable, Equatable {}
                extension Sample { typealias Value = Agent.Sessions }
                """
            #expect(`Lint.Rule Tests`.`unification typealias Tests`.findings(in: source).count == 1)
        }
    }

    extension `Lint.Rule Tests`.`unification typealias Tests`.`Edge Case` {
        @Test(arguments: ["linearGradient", "radialGradient", "clipPath", "foreignObject", "rect", "g"])
        func `a file-scope alias spelling an SVG element name is not a rename bridge`(element: String) {
            let findings = `Lint.Rule Tests`.`unification typealias Tests`.findings(
                in: "public typealias \(element) = SVG.Paint.Gradient.Linear"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `an unlisted compound alias is still a rename bridge`() {
            let findings = `Lint.Rule Tests`.`unification typealias Tests`.findings(
                in: "public typealias linearRamp = SVG.Paint.Gradient.Linear"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `an element name nested in a type is still a rename bridge`() {
            let findings = `Lint.Rule Tests`.`unification typealias Tests`.findings(
                in: "extension Sample { public typealias linearGradient = SVG.Paint.Gradient.Linear }"
            )
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`unification typealias Tests`.`Edge Case` {
        @Test
        func `an element name in its markup's namespace is not a rename bridge`() {
            let source = """
                extension SVG {
                    public typealias circle = W3C.SVG.`2`.SVGGeometry.Circle
                    public typealias g = W3C.SVG.`2`.Document.Group
                }
                extension HTML {
                    public typealias div = HTML.ContentDivision.Element
                    public typealias h1 = HTML.Heading.Element
                }
                """
            #expect(`Lint.Rule Tests`.`unification typealias Tests`.findings(in: source).isEmpty)
        }

        @Test
        func `an element name in the other markup's namespace is still a rename bridge`() {
            let source = """
                extension HTML { public typealias circle = SVG.Geometry.Disc }
                extension SVG { public typealias div = HTML.ContentDivision.Element }
                """
            #expect(`Lint.Rule Tests`.`unification typealias Tests`.findings(in: source).count == 2)
        }
    }

    extension `Lint.Rule Tests`.`unification typealias Tests`.Integration {
        @Test
        func `the repair writes the canonical type at every use in the target and removes an internal alias`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": "let package = Package(name: \"fixture\", targets: [.target(name: \"Core\")])",
                "Sources/Core/Alias.swift": "typealias SourceLocation = Text.Location\n\nfunc first() -> SourceLocation { SourceLocation(line: 1) }\n",
                "Sources/Core/Use.swift": "struct Mark {\n    let at: SourceLocation\n    let all: [SourceLocation]\n}\n",
            ])
            let proposal = Lint.Rule.`unification typealias`.repair(fixture.parsed("Sources/Core/Alias.swift"))
            guard case .edits(let edits) = proposal else {
                Issue.record("expected edits, got \(proposal)")
                return
            }
            var rewritten: [Swift::String: Swift::String] = [:]
            for edit in edits {
                if case .rewrite(let path, let contents) = edit { rewritten[path.underlying] = contents }
            }
            #expect(rewritten["Sources/Core/Alias.swift"] == "func first() -> Text.Location { Text.Location(line: 1) }\n")
            #expect(rewritten["Sources/Core/Use.swift"] == "struct Mark {\n    let at: Text.Location\n    let all: [Text.Location]\n}\n")
        }

        @Test
        func `the repair leaves a public alias, and one whose name the target declares again`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": "let package = Package(name: \"fixture\", targets: [.target(name: \"Core\")])",
                "Sources/Core/Alias.swift": "public typealias SourceLocation = Text.Location\ntypealias Row = Table.Record\n",
                "Sources/Core/Other.swift": "struct Box<Row> { let row: Row }\n",
            ])
            #expect(Lint.Rule.`unification typealias`.repair(fixture.parsed("Sources/Core/Alias.swift")) == .unchanged)
        }
    }

    extension `Lint.Rule Tests`.`unification typealias Tests`.`Edge Case` {
        @Test
        func `a backtick-quoted element name in its markup's namespace is not a rename bridge`() {
            let source = """
                extension HTML { public typealias `var` = HTML.Variable.Element }
                """
            #expect(`Lint.Rule Tests`.`unification typealias Tests`.findings(in: source).isEmpty)
        }
    }
#endif
