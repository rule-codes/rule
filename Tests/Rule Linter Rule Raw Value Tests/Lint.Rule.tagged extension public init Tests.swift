#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Raw_Value

    extension `Lint.Rule Tests` {
        @Suite
        struct `tagged extension public init Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`tagged extension public init Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String = "Sources/X/Test.swift"
        )
            -> [Diagnostic.Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`tagged extension public init`.observe(parsed, .warning).findings
        }

        static func findings(
            in source: Swift::String,
            types: Swift::Set<Swift::String>
        ) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(
                from: source,
                file: "Sources/X/Test.swift",
                types: types
            )
            return Lint.Rule.`tagged extension public init`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`tagged extension public init Tests`.Unit {
        @Test
        func `extension on bare Tagged with public init is flagged`() {
            let source = """
                extension Tagged {
                    public init(rawValue: String) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "tagged extension public init")
            }
        }

        @Test
        func `extension on Tagged generic specialization with public init is flagged`() {
            // swiftlint:disable no_tag_suffix_phantom
            let source = """
                extension Tagged<UserTag, String> {
                    public init(_ s: String) { fatalError() }
                }
                """
            // swiftlint:enable no_tag_suffix_phantom
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `extension on Tagged with internal init is permitted`() {
            let source = """
                extension Tagged {
                    init(rawValue: String) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `extension on non-Tagged type with public init is permitted`() {
            let source = """
                extension MyType {
                    public init(rawValue: String) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `extension on Tagged with multiple public inits flags each`() {
            let source = """
                extension Tagged {
                    public init(_ s: String) { fatalError() }
                    public init(value: Int) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.count == 2)
        }

        @Test
        func `extension on Tagged with public method but no public init is permitted`() {
            let source = """
                extension Tagged {
                    public func foo() {}
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`tagged extension public init Tests`.`Edge Case` {
        @Test
        func `extension on qualified Tagging Tagged is flagged`() {
            let source = """
                extension Tagging.Tagged {
                    public init(_ s: String) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `extension on Tagged with where clause not binding Underlying is flagged`() {
            let source = """
                extension Tagged where Tag: Hashable {
                    public init(_ s: String) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `extension on TaggedFoo (compound name) is not flagged`() {
            let source = """
                extension TaggedFoo {
                    public init(_ s: String) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func
            `extension on Tagged conforming to ExpressibleByIntegerLiteral is exempt per RULE-EXEMPT-2`()
        {
            let source = """
                extension Tagged: ExpressibleByIntegerLiteral {
                    public init(integerLiteral value: Int) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `extension on Tagged conforming to Decodable is exempt per RULE-EXEMPT-2`() {
            let source = """
                extension Tagged: Decodable {
                    public init(from decoder: any Decoder) throws { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `extension on Tagged conforming to RawRepresentable is exempt per RULE-EXEMPT-2`() {
            let source = """
                extension Tagged: RawRepresentable {
                    public init?(rawValue: String) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        // swiftlint:disable:next function_name_whitespace
        func
            `extension on Tagged conforming to backtick-escaped Protocol sentinel is exempt per RULE-EXEMPT-5`()
        {
            let source = """
                extension Tagged: Carrier.`Protocol` {
                    public init(value: Int) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `extension on Tagged conforming to non-witness protocol is still flagged`() {
            let source = """
                extension Tagged: CustomStringConvertible {
                    public init(_ s: String) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `free-generic-Tag domain extension with Underlying binding is admitted`() {
            let source = """
                extension Tagged where Underlying == Cardinal, Tag: ~Copyable {
                    public init(_ uint: UInt) { fatalError() }
                    public init(_ int: Int) throws(Cardinal.Error) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `free-generic-Tag domain extension with Underlying binding (single init) is admitted`() {
            let source = """
                extension Tagged where Underlying == Cardinal, Tag: ~Copyable {
                    public init(_ index: Tagged<Tag, Ordinal>) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `extension binding both Underlying and Tag is still flagged (Tag bound)`() {
            let source = """
                extension Tagged where Underlying == Cardinal, Tag == MySpecificTag {
                    public init(_ raw: Cardinal) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `where clause binding Tag but not Underlying is still flagged`() {
            let source = """
                extension Tagged where Tag == String {
                    public init(_ s: String) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public extension with init lacking its own modifier is flagged`() {
            let source = """
                public extension Tagged {
                    init(rawValue: String) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public extension with explicitly internal init is NOT flagged`() {
            let source = """
                public extension Tagged {
                    internal init(rawValue: String) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        // swiftlint:disable:next function_name_whitespace
        func
            `extension whose generic-argument content mentions Tagged is not treated as extending Tagged`()
        {
            let source = """
                extension Dictionary<String, Foo.Tagged<A, B>> {
                    public init(rawValue: String) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `bare extension on Tagged with no where clause is still flagged`() {
            let source = """
                extension Tagged {
                    public init(raw: RawValue) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `Cardinal brand-owner run self-suppresses`() {
            let source = """
                extension Tagged {
                    public init(rawValue: String) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(
                in: source,
                types: ["Cardinal"]
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `a non-brand-owner consumer run still fires`() {
            let source = """
                extension Tagged {
                    public init(rawValue: String) { fatalError() }
                }
                """
            let findings = `Lint.Rule Tests`.`tagged extension public init Tests`.findings(
                in: source,
                types: ["SomeConsumerType"]
            )
            #expect(findings.count == 1)
        }
    }
#endif
