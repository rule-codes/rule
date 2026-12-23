#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite
        struct `macro expansion short name Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`macro expansion short name Tests` {
        static func message(_ name: Swift::String) -> Swift::String {
            "[macro expansion short name]: macro-generated source refers to the type `\(name)` by a "
                + "short or unqualified name; spell the full type name."
        }

        static func findings(in source: Swift::String) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: "Sources/Value Macros/ValueMacro.swift")
            return Lint.Rule.`macro expansion short name`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`macro expansion short name Tests`.Unit {
        @Test
        func `unqualified extension target is flagged`() {
            let source = """
                struct ValueMacro: ExtensionMacro {
                    static func expansion() -> [ExtensionDeclSyntax] {
                        ["extension Value: Swift.Sendable {}"]
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            let count = findings.count
            #expect(count == 1)
            if count == 1 {
                #expect(findings[0].identifier == "macro expansion short name")
                #expect(findings[0].severity == .warning)
                #expect(findings[0].message == `Lint.Rule Tests`.`macro expansion short name Tests`.message("Value"))
            }
        }
    }

    extension `Lint.Rule Tests`.`macro expansion short name Tests`.`Edge Case` {
        @Test
        func `escape sequences are text, not type names`() {
            let source = #"""
                struct ValueMacro: MemberMacro {
                    static func expansion() -> [DeclSyntax] {
                        let members = ["a", "b"].joined(separator: "\n\n    ")
                        let tab = "\t\u{20}\\"
                        return []
                    }
                }
                """#
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `adjacent interpolations are not a type name`() {
            let source = #"""
                struct ValueMacro: ExtensionMacro {
                    static func expansion() -> [ExtensionDeclSyntax] {
                        ["extension \(type.trimmed)\(raw: conformance) {}"]
                    }
                }
                """#
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a short name repeated in one literal is one finding`() {
            let source = """
                struct ValueMacro: ExtensionMacro {
                    static func expansion() -> [ExtensionDeclSyntax] {
                        ["extension Value: Sendable {} extension Other: Sendable {}"]
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            #expect(findings.map(\.message).count == Swift::Set(findings.map(\.message)).count)
            #expect(findings.contains { $0.message == `Lint.Rule Tests`.`macro expansion short name Tests`.message("Sendable") })
        }

        @Test
        func `fully qualified extension target and inherited type are lawful`() {
            let source = """
                struct ValueMacro: ExtensionMacro {
                    static func expansion() -> [ExtensionDeclSyntax] {
                        ["extension Domain.Value: Swift.Sendable {}"]
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `fully qualified target with unqualified inherited type still fires`() {
            let source = """
                struct ValueMacro: ExtensionMacro {
                    static func expansion() -> [ExtensionDeclSyntax] {
                        ["extension Domain.Value: Sendable {}"]
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            let count = findings.count
            #expect(count == 1)
            if count == 1 {
                #expect(findings[0].message == `Lint.Rule Tests`.`macro expansion short name Tests`.message("Sendable"))
            }
        }

        @Test
        func `an alias declared in another literal of the expansion is lawful`() {
            let source = #"""
                struct ValueMacro: PeerMacro {
                    static func expansion() -> [DeclSyntax] {
                        var members: [String] = []
                        members.append("\(access)typealias Value = \(type)")
                        members.append("\(access)static var testValue: Value { \(value) }")
                        members.append("static var other: Other { \(value) }")
                        return []
                    }
                }
                """#
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            #expect(findings.map(\.message) == [`Lint.Rule Tests`.`macro expansion short name Tests`.message("Other")])
        }

        @Test
        func `non macro expansion function is out of scope`() {
            let source = """
                struct Builder {
                    static func expansion() -> Swift.String {
                        "extension Value: Swift.Sendable {}"
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`macro expansion short name Tests`.`Edge Case` {
        @Test(arguments: [
            "@storageRestrictions(initializes: _value) init(initialValue) { _value = initialValue }",
            "@inlinable @usableFromInline func value() {}",
            "@available(*, deprecated) @discardableResult @_spi(Internal) func value() {}",
        ])
        func `a compiler-defined attribute is not a short type name`(generated: Swift::String) {
            let source = """
                struct ValueMacro: AccessorMacro {
                    static func expansion() -> [AccessorDeclSyntax] {
                        ["\(generated)"]
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            #expect(findings.isEmpty, "\(generated)")
        }

        @Test
        func `an unqualified property wrapper attribute still fires`() {
            let source = """
                struct ValueMacro: MemberMacro {
                    static func expansion() -> [DeclSyntax] {
                        ["@Wrapper var x = 0"]
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`macro expansion short name Tests`.findings(in: source)
            #expect(findings.map(\.message) == [`Lint.Rule Tests`.`macro expansion short name Tests`.message("Wrapper")])
        }
    }
#endif
