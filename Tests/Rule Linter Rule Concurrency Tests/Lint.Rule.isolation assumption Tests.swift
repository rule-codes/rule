#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Linter
    import SwiftParser
    import SwiftSyntax
    import Testing
    import Text

    @testable import Rule_Linter_Rule_Concurrency

    extension `Lint.Rule Tests` {
        @Suite struct `isolation assumption Tests` {
            static let rule = Lint.Rule.`isolation assumption`

            static func findings(_ source: Swift::String, file: Swift::String = "Sources/Consumer/File.swift") -> [Diagnostic.Record] {
                rule.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
            }

            static func suppressed(_ source: Swift::String) -> Swift::Bool {
                let tree = Parser.parse(source: source)
                let suppression = Lint.Suppression.scan(tree: tree, converter: SourceLocationConverter(fileName: "test.swift", tree: tree))
                let lines = findings(source).map(\.location.line)
                return !lines.isEmpty
                    && lines.allSatisfy { suppression.suppresses(line: $0, rule: rule.id, sanctioned: rule.suppression) }
            }

            @Test func `an assumption without a directive is a finding`() {
                #expect(Self.findings("func f() { MainActor.assumeIsolated { model.x = 1 } }").count == 1)
                #expect(Self.findings("func f(_ a: A) { a.assumeIsolated { $0.x = 1 } }").count == 1)
                #expect(Self.findings("@preconcurrency import MapKit").count == 1)
                #expect(Self.findings("@preconcurrency\npublic import MapKit").count == 1)
            }

            @Test func `a plain import, other calls and tests are not`() {
                #expect(Self.findings("import MapKit\nfunc f() async { await MainActor.run { } }").isEmpty)
                #expect(Self.findings("func f() { MainActor.assumeIsolated { } }", file: "Tests/Consumer Tests/File.swift").isEmpty)
            }

            @Test func `a directive with a reason suppresses either`() {
                #expect(
                    Self.suppressed(
                        """
                        // swift-linter:disable:next isolation assumption
                        // REASON: MapKit's annotations are not Sendable; MapKit's issue 12 removes this.
                        @preconcurrency import MapKit
                        """
                    )
                )
                #expect(
                    Self.suppressed(
                        """
                        func f() {
                            // swift-linter:disable:next isolation assumption
                            // REASON: called only from the store's own isolation.
                            MainActor.assumeIsolated { model.x = 1 }
                        }
                        """
                    )
                )
            }

            @Test func `the rule's controls hold`() {
                for outcome in Self.rule.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }
        }
    }
#endif
