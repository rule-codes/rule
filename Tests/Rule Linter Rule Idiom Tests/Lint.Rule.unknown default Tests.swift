#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing
    import Text

    @testable import Rule_Linter_Rule_Idiom

    extension `Lint.Rule Tests` {
        @Suite
        struct `unknown default Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`unknown default Tests` {
        static func findings(source: Swift::String) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source)
            return Lint.Rule.`unknown default`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`unknown default Tests`.Unit {
        @Test
        func `unknown default in a switch is flagged`() {
            let source = """
                enum Kind { case byte, word, ambient, playback }
                func kind(of value: Value) -> Kind {
                  switch value {
                  case .byte: .byte
                  @unknown default: .other
                  }
                }
                """
            let findings = `Lint.Rule Tests`.`unknown default Tests`.findings(source: source)
            #expect(findings.count == 1)
            #expect(findings.first?.identifier == "unknown default")
            #expect(findings.first?.severity == .warning)
        }

        @Test
        func `explicit case handling is permitted`() {
            let source = """
                enum Kind { case byte, word, ambient, playback }
                func kind(of value: Value) -> Kind {
                  switch value {
                  case .byte: .byte
                  case .word: .word
                  }
                }
                """
            let findings = `Lint.Rule Tests`.`unknown default Tests`.findings(source: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `plain default is outside this rule`() {
            let source = """
                enum Kind { case byte, word, ambient, playback }
                func kind(of value: Value) -> Kind {
                  switch value {
                  case .byte: .byte
                  default: .other
                  }
                }
                """
            let findings = `Lint.Rule Tests`.`unknown default Tests`.findings(source: source)
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`unknown default Tests`.`Edge Case` {
        @Test
        func `each unknown default fires once across nested switches`() {
            let source = """
                enum Kind { case byte, word, ambient, playback }
                func classify(_ a: Value, _ b: Value) -> Kind {
                  switch a {
                  case .byte:
                    switch b {
                    case .byte: .byte
                    @unknown default: .other
                    }
                  @unknown default: .other
                  }
                }
                """
            let findings = `Lint.Rule Tests`.`unknown default Tests`.findings(source: source)
            #expect(findings.count == 2)
        }

        @Test
        func `unknown default inside a closure is detected`() {
            let source = """
                enum Kind { case byte, word, ambient, playback }
                let kind = values.map { value in
                  switch value {
                  case .byte: Kind.byte
                  @unknown default: Kind.other
                  }
                }
                """
            let findings = `Lint.Rule Tests`.`unknown default Tests`.findings(source: source)
            #expect(findings.count == 1)
        }

        @Test
        func `diagnostic is located at the attribute`() {
            let source = """
                enum Kind { case byte, word, ambient, playback }
                func kind(of value: Value) -> Kind {
                  switch value {
                  case .byte: .byte
                  @unknown default: .other
                  }
                }
                """
            let findings = `Lint.Rule Tests`.`unknown default Tests`.findings(source: source)
            #expect(findings.first?.location.line == 5)
            #expect(findings.first?.location.column == 3)
        }
    }

    extension `Lint.Rule Tests`.`unknown default Tests`.Unit {

        @Test
        func `unknown wildcard case is flagged`() {
            let source = """
                enum Kind { case byte, word, ambient, playback }
                switch soundCategory {
                case .ambient: break
                case .playback: break
                @unknown case _:
                  fatalError("unhandled category")
                }
                """
            let findings = `Lint.Rule Tests`.`unknown default Tests`.findings(source: source)
            #expect(findings.count == 1)
        }

        @Test
        func `unknown default keyword still fires alongside wildcard support`() {
            let source = """
                enum Kind { case byte, word, ambient, playback }
                switch soundCategory {
                case .ambient: break
                @unknown default:
                  fatalError("unhandled category")
                }
                """
            let findings = `Lint.Rule Tests`.`unknown default Tests`.findings(source: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`unknown default Tests`.Integration {
        @Test
        func `exemption analogue - an unknown-named attribute elsewhere does not fire`() {
            let source = """
                enum Kind { case byte, word, ambient, playback }
                @unknown struct Marker {}

                func kind(of value: Value) -> Kind {
                  switch value {
                  case .byte: .byte
                  case .word: .word
                  }
                }
                """
            let findings = `Lint.Rule Tests`.`unknown default Tests`.findings(source: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `self-firing control catches the published external guidance shape`() {
            let source = """
                enum Kind { case byte, word, ambient, playback }
                switch soundCategory {
                case .ambient: break
                case .playback: break
                @unknown default:
                  fatalError("unhandled category")
                }
                """
            let findings = `Lint.Rule Tests`.`unknown default Tests`.findings(source: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`unknown default Tests` {
        @Test
        func `unknown default over an enum declared elsewhere is NOT flagged`() {
            let source = """
                switch classification {
                case .signalingNaN: break
                @unknown default: break
                }
                """
            let findings = `Lint.Rule Tests`.`unknown default Tests`.findings(source: source)
            #expect(findings.isEmpty)
        }
    }
#endif
