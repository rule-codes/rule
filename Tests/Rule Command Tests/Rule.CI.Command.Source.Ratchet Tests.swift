#if Command
    import Rule
    import Source_Report
    import Testing

    @testable import Rule_Command

    extension Rule.CI.Command.Source.Ratchet {
        @Suite struct Test {
            typealias Ratchet = Rule.CI.Command.Source.Ratchet

            static let baseline = ["comment in source": 2, "raw value access": 1]
            static let revision = "0123456789abcdef0123456789abcdef01234567"

            static func overruns(_ counts: [String: Int], baseline: [String: Int] = baseline) -> [String] {
                Ratchet.overruns(repository: "rule-codes/a", counts: counts, baseline: baseline, at: revision)
            }

            @Test func `counts at or under the baseline's pass`() {
                #expect(Self.overruns(["comment in source": 2]).isEmpty)
                #expect(Self.overruns(["comment in source": 1, "raw value access": 0]).isEmpty)
                #expect(Self.overruns([:]).isEmpty)
            }

            @Test func `a count over the baseline's names the rule, both counts and the baseline commit`() {
                let overruns = Self.overruns(["comment in source": 3, "raw value access": 1])
                #expect(overruns.count == 1)
                #expect(overruns.first?.contains("3 `comment in source` findings, 2 at 0123456") == true)
            }

            @Test func `a rule the baseline has no finding of may have none`() {
                #expect(Self.overruns(["new rule": 1]).count == 1)
            }

            @Test func `a rule that finds as much at the baseline never fails by itself`() {
                #expect(Self.overruns(["new rule": 40], baseline: ["new rule": 40]).isEmpty)
            }

            @Test func `a strict run fails on an overrun and an advisory one doesn't`() {
                let strict = Rule.CI.Command.Source.Policy.strict
                let advisory = Rule.CI.Command.Source.Policy.advisory
                #expect(strict.code(status: .findings, errors: true) != 0)
                #expect(advisory.code(status: .findings, errors: true) == 0)
            }

            static func finding(_ rule: Swift.String, _ severity: Diagnostic.Severity) -> Rule.Source.Finding {
                Rule.Source.Finding(
                    rule: Rule.Source.Check.ID(engine: Rule.Source.Engine.ID("swift-linter"), token: rule),
                    diagnostic: .init(
                        location: .init(fileID: "F.swift", filePath: "Sources/M/F.swift", line: 1, column: 1),
                        severity: severity,
                        identifier: rule,
                        message: rule
                    ),
                    repair: .unavailable(.init(code: "fixture", detail: rule))
                )
            }

            @Test func `a note is not counted, a warning and an error are`() {
                let counts = Ratchet.counts([
                    Self.finding("namespace adoption typealias", .note),
                    Self.finding("comment in source", .warning),
                    Self.finding("comment in source", .error),
                ])
                #expect(counts == ["comment in source": 2])
            }

            @Test func `a note over no baseline count is no overrun`() {
                let counts = Ratchet.counts([Self.finding("namespace adoption typealias", .note)])
                #expect(Self.overruns(counts, baseline: [:]).isEmpty)
            }
        }
    }
#endif
