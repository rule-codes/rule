import GitHub
import Rule
import Testing

@testable import Rule_CI_Validation

/// Every validator registered in `Rule.CI.Validation.Registry` runs
/// against the fixture corpus copied into a private temporary root, and each
/// scenario must meet the expectation its directory declares.
extension Rule.CI.Validation.Corpus {
    @Suite
    struct Test {
        typealias Validation = Rule.CI.Validation

        /// The corpus, located from this file rather than from a working
        /// directory, so the suite behaves the same under SwiftPM, Xcode,
        /// and CI.
        static var fixtureRoot: String {
            Fixture.sibling(of: #filePath, "Fixtures")
        }

        static var corpus: Validation.Corpus { .init(root: fixtureRoot) }

        /// The README family each corpus directory's scenarios have, as a
        /// caller gives it from rule.codes' inventory.
        static let families: [String: String] = ["readme-017": "C", "readme-026": "C", "readme-160": "E"]

        /// Copy the read-only fixture data, so this suite owns its setup instead
        /// of relying on another suite's execution order or mutable fixture state.
        static func withPrivateCorpus<Result>(
            _ body: (Validation.Corpus) throws -> Result
        ) throws(Fixture.Fault) -> Result {
            let root = Fixture.temporaryPath(
                "rule-ci-validation-corpus-\(Fixture.uniqueName())"
            )
            try Fixture.copy(fixtureRoot, to: root)
            defer { try? Fixture.remove(root) }
            do {
                return try body(.init(root: root))
            } catch {
                throw Fixture.Fault(error)
            }
        }

        /// One corpus run over the registry: only
        /// findings for the directory's own rule count, `fail/` scenarios
        /// expect at least one, `pass/` and `edge/` expect none.
        struct Outcome {
            let rule: Validation.Code
            let scenario: Validation.Corpus.Scenario
            let findings: [Validation.Finding]

            var isSatisfied: Bool {
                scenario.expectation == .violating ? !findings.isEmpty : findings.isEmpty
            }

            var summary: String {
                let verdict = isSatisfied ? "PASS" : "FAIL"
                return "\(verdict) \(rule) \(scenario.expectation.rawValue)/\(scenario.name)"
                    + " (\(findings.count) finding(s))"
            }
        }

        static func run(in corpus: Validation.Corpus) throws -> (outcomes: [Outcome], unowned: [String]) {
            var outcomes: [Outcome] = []
            var unowned: [String] = []
            for directory in try corpus.ruleDirectories() {
                guard
                    let rule = Rule.CI.Validation.Registry
                        .rule(forCorpusDirectory: directory),
                    let registered = Rule.CI.Validation.Registry
                        .validator(for: rule)
                else {
                    unowned.append(directory)
                    continue
                }
                let validator: any Validation.Validator =
                    registered is Validation.Readme ? Validation.Readme(family: families[directory]) : registered
                for scenario in try corpus.scenarios(in: directory) {
                    let findings = try validator.findings(in: scenario.subject)
                        .filter { $0.rule == rule }
                    outcomes.append(Outcome(rule: rule, scenario: scenario, findings: findings))
                }
            }
            return (outcomes, unowned)
        }

        @Test func `no two validators claim the same rule`() {
            var seen: Set<Validation.Code> = []
            for validator in Rule.CI.Validation.Registry.validators {
                for rule in validator.rules {
                    #expect(!seen.contains(rule), "rule \(rule) is claimed twice")
                    seen.insert(rule)
                }
            }
        }

        @Test func `every registered rule resolves back to its validator`() {
            for rule in Rule.CI.Validation.Registry.rules {
                #expect(
                    Rule.CI.Validation.Registry.validator(for: rule) != nil
                )
            }
        }

        @Test func `the fixture corpus is where the suite expects it`() throws {
            let directories = try Self.corpus.ruleDirectories()
            // The README rules' directories.
            #expect(
                directories.count == 3,
                "expected the 3-directory corpus, found \(directories.count)"
            )
        }

        @Test func `every owned scenario meets its expectation`() throws {
            try Self.withPrivateCorpus { corpus in
                let (outcomes, unowned) = try Self.run(in: corpus)
                for outcome in outcomes where !outcome.isSatisfied {
                    Issue.record("\(outcome.summary)")
                }
                let allSatisfied = outcomes.allSatisfy { $0.isSatisfied }
                #expect(allSatisfied)
                // Guard against a silently empty run: a harness that checks
                // nothing passes everything.
                #expect(!outcomes.isEmpty)
                #expect(
                    outcomes.contains { $0.scenario.expectation == .violating && !$0.findings.isEmpty }
                )
                // Port residue is named, not silently skipped: every directory is
                // either owned by this registry or listed as residue.
                let directories = try corpus.ruleDirectories()
                let owned = Set(
                    directories.filter {
                        Rule.CI.Validation.Registry
                            .rule(forCorpusDirectory: $0) != nil
                    }
                )
                #expect(owned.isDisjoint(with: Set(unowned)))
                #expect(owned.count + unowned.count == directories.count)
            }
        }
    }
}
