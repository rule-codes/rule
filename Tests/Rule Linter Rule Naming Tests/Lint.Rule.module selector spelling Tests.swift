#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite
        struct `module selector spelling Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`module selector spelling Tests` {
        static func findings(
            _ source: Swift::String,
            file: Swift::String = "Sources/Fixture/Fixture.swift"
        ) -> [Diagnostic.Record] {
            Lint.Rule.`module selector spelling`
                .observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning)
                .findings
        }
    }

    extension `Lint.Rule Tests`.`module selector spelling Tests`.Unit {
        @Test
        func `standard library member qualification is clean in types and expressions`() {
            let findings = `Lint.Rule Tests`.`module selector spelling Tests`.findings(
                """
                struct Failure: Swift.Error {}
                func f(_ value: Swift.Int) -> Swift.String where Self: Swift.Sequence {
                    Swift.print(value)
                    return ""
                }
                """
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `imported target module member qualification is flagged`() {
            let findings = `Lint.Rule Tests`.`module selector spelling Tests`.findings(
                "import Rule_Fixture_Core\nlet value: Rule_Fixture_Core.Value? = nil"
            )
            #expect(findings.count == 1)
            #expect(findings[0].message.hasPrefix("[module selector spelling] [SOURCE-MODULE-SELECTOR]:"))
        }

        @Test
        func `module selectors are clean`() {
            let findings = `Lint.Rule Tests`.`module selector spelling Tests`.findings(
                "func f(_ value: Swift::Int) -> Swift::String { \"\" }"
            )
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`module selector spelling Tests`.`Edge Case` {
        @Test
        func `a namespace type sharing its module's name is not flagged`() {
            let findings = `Lint.Rule Tests`.`module selector spelling Tests`.findings(
                "import Lint\nlet rule: Lint.Rule? = nil\nlet other = Lint.Rule.self"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `nested qualification is flagged once`() {
            let findings = `Lint.Rule Tests`.`module selector spelling Tests`.findings(
                "import Rule_Fixture_Core\nlet index: Rule_Fixture_Core.Value.Index? = nil"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `a namespace qualified by its module selector is clean`() {
            let findings = `Lint.Rule Tests`.`module selector spelling Tests`.findings(
                """
                import W3C_XML
                let element: W3C_XML::W3C_XML.Element? = nil
                let kind = W3C_XML::W3C_XML.Element.self
                let index: Swift::String.Index? = nil
                """
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `an unnumbered namespace without its selector is still flagged`() {
            let findings = `Lint.Rule Tests`.`module selector spelling Tests`.findings(
                """
                import W3C_XML
                let element: W3C_XML.Element? = nil
                let kind = W3C_XML.Element.self
                """
            )
            #expect(findings.count == 2)
        }
    }

    extension `Lint.Rule Tests`.`module selector spelling Tests`.Integration {
        @Test
        func `imported target modules count as modules`() {
            let findings = `Lint.Rule Tests`.`module selector spelling Tests`.findings(
                """
                internal import Rule_Fixture_Core
                let value = Rule_Fixture_Core.Value()
                let type: Rule_Fixture_Core.Value.Type = Rule_Fixture_Core.Value.self
                """
            )
            #expect(findings.count == 3)
        }
    }

    extension `Lint.Rule Tests`.`module selector spelling Tests`.Integration {
        static func repaired(_ source: Swift::String) -> Swift::String? {
            let proposal = Lint.Rule.`module selector spelling`.repair(
                Lint.Source.parsed(from: source, file: "Sources/Fixture/Fixture.swift")
            )
            guard case .edits(let edits) = proposal, case .rewrite(_, let contents) = edits.first else {
                return nil
            }
            return contents
        }

        @Test
        func `repair leaves a module whose same-named type the file does not show`() {
            let source = """
                internal import Census_Schema
                func f(index: Census_Schema.Table.Index?) {
                    print(Census_Schema.Table.self)
                }
                """
            #expect(`Lint.Rule Tests`.`module selector spelling Tests`.findings(source).count == 2)
            #expect(Self.repaired(source) == nil)
        }

        @Test
        func `repair keeps a same-named type the file shows`() {
            let repaired = Self.repaired(
                """
                internal import W3C_XML
                let a: W3C_XML::W3C_XML.Element? = nil
                let b: W3C_XML.Attribute? = nil
                """
            )
            #expect(
                repaired == """
                    internal import W3C_XML
                    let a: W3C_XML::W3C_XML.Element? = nil
                    let b: W3C_XML::W3C_XML.Attribute? = nil
                    """
            )
        }

        @Test
        func `repair leaves selector spelling unchanged`() {
            let proposal = Lint.Rule.`module selector spelling`.repair(
                Lint.Source.parsed(from: "let value: Swift::Int = 0", file: "Sources/Fixture/Fixture.swift")
            )
            #expect(proposal == .unchanged)
        }
    }

    extension `Lint.Rule Tests`.`module selector spelling Tests`.`Edge Case` {
        @Test
        func `a module whose namespace type the package declares is not flagged`() {
            let findings = Lint.Rule.`module selector spelling`
                .observe(
                    Lint.Source.parsed(
                        from: "import RFC_Cookie_Core\nlet cookie: RFC_Cookie_Core.Cookie? = nil\nlet value = RFC_Cookie_Core.Cookie()",
                        file: "Tests/RFC Cookie Tests/Cookie Tests.swift",
                        types: ["RFC_Cookie_Core"]
                    ),
                    .warning
                )
                .findings
            #expect(findings.isEmpty)
        }

        @Test
        func `a specification namespace module is not flagged`() {
            let findings = `Lint.Rule Tests`.`module selector spelling Tests`.findings(
                """
                import RFC_6265
                import ISO_8824
                import INCITS_4_1986
                let cookie: RFC_6265.Cookie? = nil
                let error = ISO_8824.Error.self
                let ascii = INCITS_4_1986.ControlCharacters.lf
                """
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `a module without a numbered or declared namespace is still flagged`() {
            let findings = `Lint.Rule Tests`.`module selector spelling Tests`.findings(
                """
                import CSS_Standard
                import RFC_6265_Coder
                let value = CSS_Standard.Color.red
                let coder = RFC_6265_Coder.Coder.self
                """
            )
            #expect(findings.count == 2)
        }
    }

    extension `Lint.Rule Tests`.`module selector spelling Tests`.`Edge Case` {
        @Test
        func `a value member of a module that may share its name with a type is left alone`() {
            let source = """
                import Census_Schema
                let migrator = Census_Schema.migrator()
                let version = Census_Schema.version
                """
            #expect(`Lint.Rule Tests`.`module selector spelling Tests`.findings(source).isEmpty)
            let proposal = Lint.Rule.`module selector spelling`.repair(
                Lint.Source.parsed(from: source, file: "Sources/Fixture/Fixture.swift")
            )
            #expect(proposal == .unchanged)
        }

        @Test
        func `a value member of a same-named type the file shows keeps the type`() {
            let repaired = `Lint.Rule Tests`.`module selector spelling Tests`.Integration.repaired(
                """
                import Census_Schema
                extension Census_Schema {}
                let migrator = Census_Schema.migrator()
                """
            )
            #expect(
                repaired == """
                    import Census_Schema
                    extension Census_Schema {}
                    let migrator = Census_Schema::Census_Schema.migrator()
                    """
            )
        }
    }

    extension `Lint.Rule Tests`.`module selector spelling Tests`.`Edge Case` {
        @Test
        func `a member of a namespace type the package declares is left alone`() {
            let source = Lint.Source.parsed(
                from: "import Rule_Fixture\nlet value = Rule_Fixture.Thing()\nextension Rule_Fixture.Host {}",
                file: "Sources/Fixture/Fixture.swift",
                types: ["Rule_Fixture"]
            )
            #expect(Lint.Rule.`module selector spelling`.observe(source, .warning).findings.isEmpty)
            #expect(Lint.Rule.`module selector spelling`.repair(source) == .unchanged)
        }

        @Test
        func `a type nested in a same-named type elsewhere in the package shows the type`() {
            let declaration = Lint.Source.parsed(
                from: "extension Rule_Fixture { enum Thing {} }",
                file: "Sources/Fixture/Rule_Fixture.Thing.swift"
            )
            let source = Lint.Source.parsed(
                from: "import Rule_Fixture\nlet value = Rule_Fixture.Thing.self\nextension Rule_Fixture.Host {}",
                file: "Sources/Fixture/Fixture.swift",
                index: declaration.index
            )
            #expect(Lint.Rule.`module selector spelling`.observe(source, .warning).findings.isEmpty)
            #expect(Lint.Rule.`module selector spelling`.repair(source) == .unchanged)
        }

        @Test
        func `extending a member of a module does not show a same-named type`() {
            let source = """
                import Rule_Fixture
                extension Rule_Fixture.Host { struct Value {} }
                """
            #expect(`Lint.Rule Tests`.`module selector spelling Tests`.findings(source).count == 1)
            #expect(`Lint.Rule Tests`.`module selector spelling Tests`.Integration.repaired(source) == nil)
        }

        @Test
        func `the module selector before the same-named type is clean`() {
            let findings = `Lint.Rule Tests`.`module selector spelling Tests`.findings(
                "import Rule_Codes\nlet host: Rule_Codes::Rule_Codes.Host? = nil"
            )
            #expect(findings.isEmpty)
        }
    }
#endif
