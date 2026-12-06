import Lint
import Linter_Rules
import Linter_Rules_Test_Support
import SwiftParser
import Testing

@testable import Linter_Rule_Rules

/// Converts every rule declared across the 18 rule.codes rule packs to a
/// hand-maintained master list. This is the same enumeration the #1
/// source-level review performed by hand, since amended: 90 declared
/// rules at #26 origination, +3 (#29/#30/#31 — sending return conditional
/// sendable state, protocol sentinel under generic front door, foundation
/// integration leaf target) landed enabled without a matching update
/// here, discovered and backfilled here — 93 declared rules, 92 enabled +
/// 1 deliberate exclusion — this test converts that receipt into a
/// standing gate: whoever adds or removes a rule from a pack MUST update
/// this list in the same change, or the composition-drift test below
/// fails and says exactly which id is missing or extra.
///
/// NOTE: this list is deliberately NOT derived by any form of runtime
/// reflection — Swift has none for static members — so it is exactly as
/// current as the last person who touched a rule pack kept it. That is
/// the property this test exists to enforce.
private let allDeclaredRuleIDs: Swift::Set<Swift::String> = [
    // Allocation pack (rule-codes/rule#44).
    "append loop without reserve",
    "array of literal count",
    "array of utf8 view",
    "sort then extreme",
    "split then pick",
    "transform then join",
    "transform then reduce",
    "ad hoc box class",
    // Architecture pack (TX-A2, swift-compositions/swift-linter#44).
    "architecture foundation type",
    "architecture namespace shape",
    "associated type shadows namespace",
    "bare string dependency",
    "benchmark timed required",
    "binary serializable rawvalue uint8",
    "binary serializable uint8 witness",
    "bitpattern rawvalue chain",
    "bool public parameter",
    "bounded index static capacity",
    "byte conforms to arithmetic protocol",
    "c type in public api",
    "callback result over throws thunk",
    "canimport conditional",
    "chained rawvalue access",
    "closure typed throws annotation",
    "compound identifier",
    // Concept map pair (coenttb/work#239).
    "concept parallel",
    "raw concept",
    // Naming grammar pair (#65, principal directive 2026-08-09).
    "manifest naming grammar",
    "macro expansion short name",
    "path dependency",
    "redirected dependency url",
    "agpl license",
    "commercial license",
    "type name capital",
    "canonical settings tail",
    "declarative manifest",
    "statement where expression fits",
    "existential parameter",
    "platform floor",
    "top level type owner",
    "claimed path owner",
    "duplicate type path",
    "capability before noun",
    "cross package type splice",
    "libc import in composition",
    "untraited partial dependency",
    "unnamed product trait",
    "no primary target",
    "product name",
    "stratum target",
    "empty target",
    "trait consistency",
    "module selector spelling",
    "ascii identifier",
    "exported import",
    "comment in source",
    "fatal error outside tests",
    "task sleep",
    "lock value escape",
    "legacy lock",
    "detached task",
    "discarded task",
    "unchecked sendable without reason",
    "unconditional unchecked sendable",
    "isolation assumption",
    "retained self in task loop",
    "state split across await",
    "default isolation",
    "unchecked try outside tests",
    "test target naming",
    "default trait",
    "path name grammar",
    "compound platform namespace root",
    "compound suite name",
    "compound type name",
    "configuration before content",
    "count minus one",
    "counter loop iteration",
    "standard sequence forEach",
    "dead case per platform",
    "diagnostic message format",
    "do throws for typed catch",
    "do throws for typed catch with throw",
    "extension file naming",
    "file name nested path",
    "windows path name",
    "foundation import",
    "foundation integration leaf target",
    "forbidden license header",
    "hoisted error in public throws",
    "hoisted protocol alias",
    "int public parameter",
    "intermediate binding then return",
    "lifecycle order",
    "lifecycle typealias review",
    "minimal type body",
    "namespace adoption typealias",
    "nested tag",
    "nonisolated unsafe without invariant",
    "optimize suppression attribute",
    "optionset shell pattern",
    "parameter position",
    "package policy revision 1",
    "performance suite serialized",
    "phantom generic error in typed throws",
    "phantom suppression",
    "platform layer import",
    "pointer advanced by",
    "property named flags",
    "protocol sentinel under generic front door",
    "raw value access",
    "redundant prefix",
    "result wrapper for rethrows shim",
    "single type namespace",
    "single type per file",
    "sli literal",
    "stdlib forwarder outside sli",
    "string utf8 scanning",
    "suite categories",
    "swift protocol qualification",
    "tag suffix",
    "tagged extension public init",
    "tagged unchecked with typed alternative",
    "test display name string",
    "test file suffix",
    "test function naming",
    "throwing wrapper init",
    "try optional",
    "type transform placement",
    "uint8 ascii extension",
    "uint8 conforms to byte protocol",
    "uint8 forwarder missing disfavored",
    "unchecked call site",
    "unchecked sendable revalidation anchor",
    "unification typealias",
    "unknown default",
    "unlabeled lifecycle closure",
    "unsafe assignment granularity",
    "untyped throws",
    "upward layer edge",
    "variable named impl",
    "wrapper backing exposed",
    "forwarder",
    "hoisted name underscore",
    "xctest import",
    "xcuitest reference",
    "zero or one literal",
    "target import edge",
    "for loop in result builder",
    "unsafe storage visibility",
    "suppression reason required",
    "platform framework import",
    "test support dependency",
    "target kind",
    "unused package dependency",
    "trait conditional product dependency",
]

/// Rule ids declared in the package that are deliberately NOT enabled in
/// `Lint.Rule.Bundle.rule`, with the citation to why. Distinguishes
/// "deliberately deferred" from "accidentally dropped" — nothing else in
/// the source tells a reader which one a missing id means.
private let deliberateExclusions: Swift::Set<Swift::String> = [
    // [BENCH-003] deferred 2026-05-18 — depends on swift-testing's
    // `.timed()` trait, which isn't production-ready yet. See the
    // re-enable condition documented at the `.enable` call site's comment
    // in Lint.Rule.Bundle.rule.swift.
    "benchmark timed required",
    // TEST-005's mandatory category scaffold is obsolete. The active suite
    // naming rule now enforces only the `<Domain>.Test` subdomain.
    "suite categories",
    // License-header policy is intentionally undecided.
    "forbidden license header",
    // Semantic argument order can be clearer than trailing-closure order.
    "parameter position",
    // Swift 6.4 accepts and optimizes nested generic-owner Error types.
    "phantom generic error in typed throws",
]

@Suite
struct `Lint Rule Bundle rule Tests` {
    @Suite struct Unit {}
    @Suite struct `Edge Case` {}
    @Suite struct Integration {}
    @Suite struct `Composition` {}
    @Suite struct `Id integrity` {}
}

/// `Lint.Rule.Bundle.rule` is `Lint.Rule.Bundle.universal + [...]` —
/// the FULL enabled-id set therefore always contains every universal id
/// too, by construction. Every test below that means to reason about
/// "what THIS package's 18 rule packs contribute" first subtracts the
/// universal tier's own ids back out, or it would be comparing the
/// master list against a set it can never equal.
private func ruleContributedEnabledIDs() -> Swift::Set<Swift::String> {
    let universalIDs = Swift::Set(Lint.Rule.Bundle.universal.map(\.rule.id.underlying))
    let enabledIDs = Swift::Set(
        Lint.Rule.Bundle.rule
            .filter { $0.mode == .enabled }
            .map(\.rule.id.underlying)
    )
    return enabledIDs.subtracting(universalIDs)
}

extension `Lint Rule Bundle rule Tests`.`Composition` {
    @Test
    func `every declared rule is either enabled in the bundle or a deliberate exclusion`() {
        let accountedFor = ruleContributedEnabledIDs().union(deliberateExclusions)
        let missing = allDeclaredRuleIDs.subtracting(accountedFor)
        #expect(
            missing.isEmpty,
            "Declared rule(s) neither enabled in Lint.Rule.Bundle.rule nor listed as a deliberate exclusion — update the master list in this test if this is a new rule, or enable/exclude it in the bundle: \(missing.sorted())"
        )
    }

    @Test
    func `every id this test tracks is actually declared by some rule in the package`() {
        // Regression guard on the master list itself: an id that's been
        // renamed or removed from a pack but not updated here would let the
        // composition-drift test above pass for the wrong reason (both sides
        // silently missing the same stale id).
        let accountedFor = ruleContributedEnabledIDs().union(deliberateExclusions)
        let extra = accountedFor.subtracting(allDeclaredRuleIDs)
        #expect(
            extra.isEmpty,
            "Bundle enables (or this test excludes) id(s) not in the master list — the master list is stale: \(extra.sorted())"
        )
    }

    @Test
    func `deliberate exclusions are absent from the enabled bundle`() {
        let enabledIDs = ruleContributedEnabledIDs()
        for excluded in deliberateExclusions {
            #expect(
                !enabledIDs.contains(excluded),
                "'\(excluded)' is documented as a deliberate exclusion but is enabled in the bundle — either the exclusion has been lifted (update this test) or it was re-enabled by accident before its stated condition was met."
            )
        }
    }
}

extension `Lint Rule Bundle rule Tests`.`Id integrity` {
    @Test
    func `rule bundle rule ids are unique`() {
        let ids = Lint.Rule.Bundle.rule.map(\.rule.id.underlying)
        let unique = Swift::Set(ids)
        #expect(
            ids.count == unique.count,
            "Duplicate rule id(s) in Lint.Rule.Bundle.rule — consumers write these ids in suppression directives and configuration; a collision is silently ambiguous."
        )
    }

    @Test
    func `rule-declared ids do not collide with the universal-tier bundle`() {
        // Compares the 18 rule.codes packs' OWN declared ids (not the
        // concatenated bundle, which trivially contains every universal id)
        // against the universal tier.
        let universalIDs = Swift::Set(Lint.Rule.Bundle.universal.map(\.rule.id.underlying))
        let collisions = allDeclaredRuleIDs.intersection(universalIDs)
        #expect(
            collisions.isEmpty,
            "Rule-tier id(s) collide with the universal tier — an upstream rename could produce this without either side's own test suite noticing: \(collisions.sorted())"
        )
    }
}

extension `Lint Rule Bundle rule Tests`.`Composition` {
    @Test
    func `every control declares the applicability its rule observes`() {
        for entry in Lint.Rule.Bundle.rule {
            for control in entry.rule.controls {
                let observation = entry.rule.observe(
                    Lint.Source.parsed(
                        from: control.source,
                        file: control.path.underlying,
                        types: Lint.Brand.types(in: Parser.parse(source: control.source)),
                        index: Lint.Source.Index(control: control)
                    ),
                    .warning
                )
                #expect(
                    observation.applicability == control.applicability,
                    "\(entry.rule.id.underlying): control \(control.id.underlying) declares \(control.applicability), the rule observes \(observation.applicability)"
                )
            }
        }
    }

    @Test
    func `every applicable control yields its declared finding count`() {
        for entry in Lint.Rule.Bundle.rule {
            for control in entry.rule.controls where control.applicability == .applicable {
                let observation = entry.rule.observe(
                    Lint.Source.parsed(
                        from: control.source,
                        file: control.path.underlying,
                        types: Lint.Brand.types(in: Parser.parse(source: control.source)),
                        index: Lint.Source.Index(control: control)
                    ),
                    .warning
                )
                #expect(
                    observation.findings.count == control.expectation.count,
                    "\(entry.rule.id.underlying): control \(control.id.underlying) expects \(control.expectation.count) findings, the rule observes \(observation.findings.count)"
                )
            }
        }
    }
}

extension `Lint Rule Bundle rule Tests` {
    @Suite struct `Severity` {}

    static func effectiveSeverity(of id: Swift::String) -> Diagnostic.Severity? {
        Lint.Rule.Bundle.rule
            .first { $0.rule.id.underlying == id }
            .map { $0.severity ?? $0.rule.severity.default }
    }
}

extension `Lint Rule Bundle rule Tests`.`Severity` {
    @Test(arguments: [
        "architecture namespace shape",
        "binary serializable uint8 witness",
        "borrowing self short circuit",
        "default trait",
        "hoisted protocol alias",
        "mock factory zero collision",
        "nested tag",
        "redirected dependency url",
        "uint8 ascii extension",
        "byte conforms to arithmetic protocol",
        "convention c representability",
        "dead case per platform",
        "platform layer import",
        "sendable struct with class member",
        "suppression reason required",
        "test file suffix",
        "typed throws cannot use self error",
        "uint8 conforms to byte protocol",
        "uint8 forwarder missing disfavored",
        "unchecked sendable revalidation anchor",
        "wrapper backing exposed",
        "agpl license",
        "xctest import",
    ])
    func `rules graduated after two clean fleet measurements are errors`(id: Swift::String) {
        #expect(`Lint Rule Bundle rule Tests`.effectiveSeverity(of: id) == .error)
    }

    @Test(arguments: ["raw value access", "string utf8 scanning", "unchecked call site"])
    func `rules whose findings the code meets are errors`(id: Swift::String) {
        #expect(`Lint Rule Bundle rule Tests`.effectiveSeverity(of: id) == .error)
    }

    @Test
    func `lifecycle typealias review stays a note`() {
        #expect(`Lint Rule Bundle rule Tests`.effectiveSeverity(of: "lifecycle typealias review") == .note)
    }
}

extension Lint.Source.Index {
    fileprivate init(control: Lint.Rule.Control) {
        self = control.index(tree: Parser.parse(source: control.source), parse: { Parser.parse(source: $0) })
    }
}

// A rule whose message tells the author to suppress a site with `swift-linter:disable:next` sanctions that directive:
// with the default policy the linter ignores it and the finding stays (swift-institute/institute#285).
extension `Lint Rule Bundle rule Tests` {
    @Suite struct `Suppression` {}
}

extension `Lint Rule Bundle rule Tests`.`Suppression` {
    @Test(arguments: [
        "zero or one literal",
        "count minus one",
        "string utf8 scanning",
        "for loop in result builder",
        "compound identifier",
        "optimize suppression attribute",
        "bitpattern rawvalue chain",
        "chained rawvalue access",
        "raw value access",
        "unchecked call site",
    ])
    func `a rule that documents disable next sanctions it`(id: Swift::String) {
        let rule = Lint.Rule.Bundle.rule.first { $0.rule.id.underlying == id }?.rule
        #expect(rule?.suppression.sanctions(.next) == true, "\(id)")
    }

    /// Only the rules this package declares: a universal-tier rule is declared, and fixed, in swift-linter-rules.
    @Test
    func `every rule of the bundle whose message advertises disable next sanctions it`() {
        for entry in Lint.Rule.Bundle.rule where allDeclaredRuleIDs.contains(entry.rule.id.underlying) {
            for control in entry.rule.controls where control.applicability == .applicable {
                let observation = entry.rule.observe(
                    Lint.Source.parsed(
                        from: control.source,
                        file: control.path.underlying,
                        types: Lint.Brand.types(in: Parser.parse(source: control.source)),
                        index: Lint.Source.Index(control: control)
                    ),
                    .warning
                )
                let directive = "swift-linter:disable:next \(entry.rule.id.underlying)"
                guard observation.findings.contains(where: { $0.message.contains(directive) }) else { continue }
                #expect(
                    entry.rule.suppression.sanctions(.next),
                    "\(entry.rule.id.underlying): its message tells the author to write swift-linter:disable:next, which the rule does not sanction"
                )
            }
        }
    }
}
