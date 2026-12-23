#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Idiom

    extension `Lint.Rule Tests` {
        @Suite
        struct `string utf8 scanning Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`string utf8 scanning Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`string utf8 scanning`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`string utf8 scanning Tests`.Unit {
        @Test
        func `unicodeScalars firstIndex is flagged`() {
            let source = """
                func find(in content: String) -> String.Index? {
                    content.unicodeScalars.firstIndex(of: "\\n")
                }
                """
            let findings = `Lint.Rule Tests`.`string utf8 scanning Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "string utf8 scanning")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `for in unicodeScalars is flagged`() {
            let source = """
                func op(_ content: String) {
                    for scalar in content.unicodeScalars {
                        handle(scalar)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`string utf8 scanning Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `multiple unicodeScalars accesses each flagged`() {
            let source = """
                func op(_ a: String, _ b: String) -> Bool {
                    a.unicodeScalars.count == b.unicodeScalars.count
                }
                """
            let findings = `Lint.Rule Tests`.`string utf8 scanning Tests`.findings(in: source)
            #expect(findings.count == 2)
        }
    }

    extension `Lint.Rule Tests`.`string utf8 scanning Tests`.`Edge Case` {
        @Test
        func `utf8 access is NOT flagged`() {
            let source = """
                func find(in content: String) -> String.Index? {
                    content.utf8.firstIndex(of: 0x0A)
                }
                """
            let findings = `Lint.Rule Tests`.`string utf8 scanning Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `direct character access is NOT flagged`() {
            let source = """
                func op(_ content: String) -> Character? {
                    content.first
                }
                """
            let findings = `Lint.Rule Tests`.`string utf8 scanning Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `utf16 access is NOT flagged - rule scopes to unicodeScalars only`() {
            let source = """
                func op(_ content: String) -> String.UTF16View {
                    content.utf16
                }
                """
            let findings = `Lint.Rule Tests`.`string utf8 scanning Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `unrelated member named unicodeScalars on non-String is still flagged`() {
            let source = """
                struct Custom {
                    var unicodeScalars: Int { 0 }
                }
                let x = Custom().unicodeScalars
                """
            let findings = `Lint.Rule Tests`.`string utf8 scanning Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].message.contains("The code changes"))
                #expect(!findings[0].message.contains("SwiftLint"))
            }
        }

        @Test
        func `file importing Foundation is out of scope - no findings at all`() {
            let source = """
                import Foundation

                func find(in content: String) -> String.Index? {
                    content.unicodeScalars.firstIndex(of: "\\n")
                }
                """
            let findings = `Lint.Rule Tests`.`string utf8 scanning Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `file importing FoundationEssentials is out of scope`() {
            let source = """
                import FoundationEssentials

                func find(in content: String) -> String.Index? {
                    content.unicodeScalars.firstIndex(of: "\\n")
                }
                """
            let findings = `Lint.Rule Tests`.`string utf8 scanning Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `file with no Foundation import is still in scope`() {
            let source = """
                import SwiftSyntax

                func find(in content: String) -> String.Index? {
                    content.unicodeScalars.firstIndex(of: "\\n")
                }
                """
            let findings = `Lint.Rule Tests`.`string utf8 scanning Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`string utf8 scanning Tests`.`Edge Case` {
        @Test
        func `a loop folding by general category is NOT flagged`() {
            let source = """
                func folded(_ text: String) -> String {
                    var result = String.UnicodeScalarView()
                    for scalar in text.unicodeScalars {
                        if scalar.properties.generalCategory == .nonspacingMark { continue }
                        result.append(scalar)
                    }
                    return String(result)
                }
                """
            let findings = `Lint.Rule Tests`.`string utf8 scanning Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a printable predicate over general category is NOT flagged`() {
            let source = """
                func isPrintable(_ text: String) -> Bool {
                    text.unicodeScalars.allSatisfy { scalar in
                        scalar.properties.generalCategory != .control
                            && scalar.properties.generalCategory != .format
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`string utf8 scanning Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a scalar loop that never reads properties is still flagged`() {
            let source = """
                func newlines(_ text: String) -> Int {
                    var count = 0
                    for scalar in text.unicodeScalars where scalar == "\\n" { count += 1 }
                    return count
                }
                """
            let findings = `Lint.Rule Tests`.`string utf8 scanning Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `a properties read outside the scalar predicate does not exempt the scan`() {
            let source = """
                func find(_ text: String, _ marker: Unicode.Scalar) -> String.Index? {
                    guard marker.properties.isAlphabetic else { return nil }
                    return text.unicodeScalars.firstIndex(of: marker)
                }
                """
            let findings = `Lint.Rule Tests`.`string utf8 scanning Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }
#endif
