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
        struct `diagnostic message format Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`diagnostic message format Tests` {
        static func findings(
            in source: String,
            file: String = "Sources/Rules/Lint.Rule.Demo.Example.swift"
        ) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`diagnostic message format`.observe(parsed, .warning).findings
        }

        static func declaration(message: String) -> String {
            """
            enum Demo {
              static let message = "\(message)"
            }
            """
        }
    }

    extension `Lint.Rule Tests`.`diagnostic message format Tests`.Unit {
        @Test
        func `a conforming message with a skill-ID citation is NOT flagged`() {
            let source = `Lint.Rule Tests`.`diagnostic message format Tests`.declaration(
                message: "[try_optional] [API-ERR-001]: prefer typed throws over try?"
            )
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `every canonical citation form is accepted`() {
            for message in [
                "[api_err] [API-ERR-001]: description",
                "[no_try_optional] feedback_no_try_optional: description",
                "[typed_throws] Research/typed-throws-rationale.md: description",
                "[pattern-005b] [PATTERN-005b]/[MEM-SAFE-002]: description",
                "[typed_throws] typed-throws-rationale.md: description",
            ] {
                let source = `Lint.Rule Tests`.`diagnostic message format Tests`.declaration(message: message)
                let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: source)
                #expect(findings.isEmpty, "expected no finding for \(message)")
            }
        }

        @Test
        func `a conforming message split across a plus-chain is NOT flagged`() {
            let source = """
                enum Demo {
                  static let message: Swift.String =
                    "[canimport_conditional] "
                    + "[PATTERN-004a]: platform identity check uses canImport"
                    + " on a platform-prefixed module."
                }
                """
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a message without the leading rule-id bracket is flagged`() {
            let source = `Lint.Rule Tests`.`diagnostic message format Tests`.declaration(
                message: "prefer typed throws over try?"
            )
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: source)
            let count = findings.count
            #expect(count == 1)
            if count == 1 {
                #expect(findings[0].identifier == "diagnostic message format")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `a message without a citation separator colon is flagged`() {
            let source = `Lint.Rule Tests`.`diagnostic message format Tests`.declaration(
                message: "[try_optional] prefer typed throws over try?"
            )
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `a colon not followed by whitespace is flagged`() {
            let source = `Lint.Rule Tests`.`diagnostic message format Tests`.declaration(
                message: "[try_optional] [API-ERR-001]:description"
            )
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `an empty citation is flagged`() {
            for message in [
                "[try_optional] : description",
                "[try_optional] ",
            ] {
                let source = `Lint.Rule Tests`.`diagnostic message format Tests`.declaration(message: message)
                let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: source)
                #expect(findings.count == 1, "expected a finding for \(message)")
            }
        }

        @Test
        func `a rule id that is not snake_case or kebab-case is flagged`() {
            for message in [
                "[API-ERR-001] citation: description",
                "[foundation import] [ARCH-LAYER-007]: description",
                "[] citation: description",
            ] {
                let source = `Lint.Rule Tests`.`diagnostic message format Tests`.declaration(message: message)
                let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: source)
                #expect(findings.count == 1, "expected a finding for \(message)")
            }
        }

        @Test
        func `no closing bracket is flagged`() {
            let source = `Lint.Rule Tests`.`diagnostic message format Tests`.declaration(
                message: "[try_optional citation: description"
            )
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `no whitespace after the rule-id bracket is flagged`() {
            let source = `Lint.Rule Tests`.`diagnostic message format Tests`.declaration(
                message: "[try_optional][API-ERR-001]: description"
            )
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `a malformed plus-chain message is flagged once`() {
            let source = """
                enum Demo {
                  static let message =
                    "prefer typed throws"
                    + " over try? — see the throws pack."
                }
                """
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`diagnostic message format Tests`.`Edge Case` {
        @Test
        func `a type annotation on the declaration is still matched`() {
            let source = """
                enum Demo {
                  static let message: Swift.String = "no format here at all"
                }
                """
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `access modifiers on the declaration are still matched`() {
            for modifier in ["public", "internal", "package", "@usableFromInline internal"] {
                let source = """
                    enum Demo {
                      \(modifier) static let message = "no format here"
                    }
                    """
                let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: source)
                #expect(findings.count == 1, "expected a finding for \(modifier)")
            }
        }

        @Test
        func `a NON-static message property is NOT matched`() {
            let source = """
                struct Demo {
                  let message = "no format here"
                }
                """
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a static VAR message is NOT matched`() {
            let source = """
                enum Demo {
                  static var message = "no format here"
                }
                """
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a static let with a DIFFERENT name is NOT matched`() {
            let source = """
                enum Demo {
                  static let diagnosticText = "no format here"
                }
                """
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a non-literal initializer is out of the mechanical check's scope`() {
            let source = """
                enum Demo {
                  static let message = Demo.compose()
                  static func compose() -> Swift.String { "" }
                }
                """
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a chain that STARTS with a literal is checked against its leading literals`() {
            let source = """
                enum Demo {
                  static let message = "no format here " + Demo.tail
                  static let tail = ""
                }
                """
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `a conforming prefix with a non-literal tail is NOT flagged`() {
            let source = """
                enum Demo {
                  static let message = "[demo_rule] [API-ERR-001]: description " + Demo.tail
                  static let tail = ""
                }
                """
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `empty source produces no findings`() {
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(in: "")
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`diagnostic message format Tests`.Unit {
        private static let malformed = `Lint.Rule Tests`.`diagnostic message format Tests`.declaration(
            message: "no format here"
        )

        @Test
        func `an ordinary source file is NOT in scope`() {
            for path in [
                "Sources/Rules/Helpers.swift",
                "Sources/Rules/Lint.Configuration.swift",
                "Sources/Rules/Rule.Demo.Example.swift",
            ] {
                let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(
                    in: Self.malformed,
                    file: path
                )
                #expect(findings.isEmpty, "expected no finding for \(path)")
            }
        }

        @Test
        func `the namespace placeholder file is NOT in scope`() {
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(
                in: Self.malformed,
                file: "Sources/Rules/Lint.Rule.Demo.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `a rule file outside a Sources tree is NOT in scope`() {
            for path in [
                "Lint.Rule.Demo.Example.swift",
                "Tests/Rules Tests/Lint.Rule.Demo.Example Tests.swift",
                "Experiments/Lint.Rule.Demo.Example.swift",
            ] {
                let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(
                    in: Self.malformed,
                    file: path
                )
                #expect(findings.isEmpty, "expected no finding for \(path)")
            }
        }

        @Test
        func `a hidden directory segment is NOT in scope`() {
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(
                in: Self.malformed,
                file: ".build/checkouts/dep/Sources/Rules/Lint.Rule.Demo.Example.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `a rule file with MORE than four dotted segments is in scope`() {
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(
                in: Self.malformed,
                file: "Sources/Rules/Lint.Rule.Demo.Example.Fix.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `a nested Sources tree is in scope`() {
            let findings = `Lint.Rule Tests`.`diagnostic message format Tests`.findings(
                in: Self.malformed,
                file: "checkouts/some-package/Sources/Rule Pack/Lint.Rule.Demo.Example.swift"
            )
            #expect(findings.count == 1)
        }
    }
#endif
