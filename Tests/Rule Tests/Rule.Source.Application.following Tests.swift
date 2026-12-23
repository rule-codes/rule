#if Command
    import Git
    import Rule
    import Rule_Source_Policy
    import Source_Measurement
    import Testing

    @testable import Rule_Source

    extension Rule.Source.Application {
        @Suite struct `following Tests` {
            static let root = "/fork/"
            static let file = "/fork/Sources/Support/XCTest.swift"
            static let subject = Rule.Source.Subject(identity: "rule-forks/fixture@\(Swift.String(repeating: "a", count: 40))", root: "/fork", artifacts: [])

            static func finding(_ engine: Swift.String, _ token: Swift.String, line: Swift.UInt, path: Swift.String = file) -> Rule.Source.Finding {
                .init(
                    rule: .init(engine: .init(engine), token: token),
                    diagnostic: .init(
                        location: .init(fileID: path, filePath: "\(path)", line: .init(line), column: 1),
                        severity: .error,
                        identifier: token,
                        message: "an import of XCTest"
                    ),
                    repair: .unavailable(.init(code: "unavailable", detail: path))
                )
            }

            static func measurement(
                _ engine: Swift.String,
                findings: [Rule.Source.Finding],
                suppressions: [Rule.Source.Finding] = []
            ) -> Rule.Source.Measurement {
                .init(
                    engine: .init(engine),
                    subject: subject,
                    rules: .init(active: [], applicable: []),
                    files: [file],
                    suppressions: suppressions,
                    verdict: findings.isEmpty ? .clean : .findings(findings)
                )
            }

            static func findings(_ measurement: Rule.Source.Measurement) -> [Rule.Source.Finding] {
                guard case .findings(let findings) = measurement.verdict else { return [] }
                return findings
            }

            @Test func `SwiftLint's XCTest import finding follows swift-linter's suppression on its line`() {
                let linter = Self.measurement(
                    "swift-linter",
                    findings: [],
                    suppressions: [Self.finding("swift-linter", "xctest import", line: 3, path: "Sources/Support/XCTest.swift")]
                )
                let swiftLint = Self.measurement("swiftlint", findings: [Self.finding("swiftlint", "no_xctest_import", line: 3)])
                let followed = Rule.Source.Application.following([linter, swiftLint], root: Self.root)
                #expect(Self.findings(followed[1]).isEmpty)
                #expect(followed[1].suppressions.map(\.rule.token) == ["no_xctest_import"])
            }

            @Test func `a finding on another line, or of another rule, stays`() {
                let linter = Self.measurement(
                    "swift-linter",
                    findings: [],
                    suppressions: [Self.finding("swift-linter", "xctest import", line: 3)]
                )
                let kept = [Self.finding("swiftlint", "no_xctest_import", line: 4), Self.finding("swiftlint", "force_try", line: 3)]
                let swiftLint = Self.measurement("swiftlint", findings: kept)
                let followed = Rule.Source.Application.following([linter, swiftLint], root: Self.root)
                #expect(Self.findings(followed[1]) == kept)
                #expect(followed[1].suppressions.isEmpty)
            }

            @Test func `with no swift-linter suppression the SwiftLint finding stays`() {
                let linter = Self.measurement("swift-linter", findings: [Self.finding("swift-linter", "xctest import", line: 3)])
                let kept = [Self.finding("swiftlint", "no_xctest_import", line: 3)]
                let followed = Rule.Source.Application.following([linter, Self.measurement("swiftlint", findings: kept)], root: Self.root)
                #expect(Self.findings(followed[1]) == kept)
            }
        }
    }
#endif
