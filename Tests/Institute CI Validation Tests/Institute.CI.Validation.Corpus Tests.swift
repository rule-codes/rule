import GitHub_Standard
import Institute_CI_Model
import Institute_CI_Validation
public import Institute_Model
import Testing

@testable import Institute_CI_Validation

/// Every validator registered in `Institute.CI.Validation.Registry` runs
/// against the fixture corpus copied into a private temporary root, and each
/// scenario must meet the expectation its directory declares.
@Suite
struct InstituteValidationCorpusTests {
    typealias Validation = Institute.CI.Validation

    /// The corpus, located from this file rather than from a working
    /// directory, so the suite behaves the same under SwiftPM, Xcode,
    /// and CI.
    static var fixtureRoot: String {
        FixtureFiles.sibling(of: #filePath, "Fixtures")
    }

    static var corpus: Validation.Corpus { .init(root: fixtureRoot) }

    /// Copy the read-only fixture data, so this suite owns its setup instead
    /// of relying on another suite's execution order or mutable fixture state.
    static func withPrivateCorpus<Result>(
        _ body: (Validation.Corpus) throws -> Result
    ) throws -> Result {
        let root = FixtureFiles.temporaryPath(
            "institute-ci-validation-corpus-\(FixtureFiles.uniqueName())"
        )
        try FixtureFiles.copy(fixtureRoot, to: root)
        do {
            let result = try body(.init(root: root))
            try FixtureFiles.remove(root)
            return result
        } catch {
            // swift-linter:disable:next try optional
            // REASON: The original setup or assertion failure is the verdict.
            try? FixtureFiles.remove(root)
            throw error
        }
    }

    /// One corpus run over the registry: only
    /// findings for the directory's own rule count, `fail/` scenarios
    /// expect at least one, `pass/` and `edge/` expect none.
    struct Outcome {
        let rule: Validation.Rule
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
                let rule = Institute.CI.Validation.Registry
                    .rule(forCorpusDirectory: directory),
                let validator = Institute.CI.Validation.Registry
                    .validator(for: rule)
            else {
                unowned.append(directory)
                continue
            }
            for scenario in try corpus.scenarios(in: directory) {
                let findings = try validator.findings(in: scenario.subject)
                    .filter { $0.rule == rule }
                outcomes.append(Outcome(rule: rule, scenario: scenario, findings: findings))
            }
        }
        return (outcomes, unowned)
    }

    @Test func `no two validators claim the same rule`() {
        var seen: Set<Validation.Rule> = []
        for validator in Institute.CI.Validation.Registry.validators {
            for rule in validator.rules {
                #expect(!seen.contains(rule), "rule \(rule) is claimed twice")
                seen.insert(rule)
            }
        }
    }

    @Test func `every registered rule resolves back to its validator`() {
        for rule in Institute.CI.Validation.Registry.rules {
            #expect(
                Institute.CI.Validation.Registry.validator(for: rule) != nil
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
                    Institute.CI.Validation.Registry
                        .rule(forCorpusDirectory: $0) != nil
                }
            )
            #expect(owned.isDisjoint(with: Set(unowned)))
            #expect(owned.count + unowned.count == directories.count)
        }
    }
}
