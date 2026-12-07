public import Rule
import Rule_Counted

extension Rule.Application.Allocations {
    /// One library target's counted calls while `--count` builds and runs them.
    struct Counting {
        let library: Rule::Rule.Counted.Manifest.Library
        var plan: Rule::Rule.Counted.Plan
        /// The public calls the target declares: its functions, initializers and computed properties.
        let declared: Swift.Int
        /// The hand-written counted calls under Tests/Allocations/<target>, by path.
        let written: [Swift.String]
        /// The declarations hand-written calls name, whose generated calls were not written.
        var byHand: [Swift.String] = []
        /// The modules the target's sources import publicly, which its suite imports.
        var imports: [Swift.String] = []
        /// The calls the compiler refused, and the calls whose run stopped the test process.
        var refused: [(declaration: Swift.String, message: Swift.String)] = []
        var stopped: [Swift.String] = []
        /// The count each call made and the count it expected, by the name it printed: a generated call's test, or
        /// the declaration a hand-written call names.
        var counts: [Swift.String: Swift.Int] = [:]
        var expected: [Swift.String: Swift.Int] = [:]
        /// The target's public declarations, and what the compiler said of the platform conditions they are
        /// declared under.
        var declarations: [Rule::Rule.Counted.Declaration] = []
        var decided: [Swift.String: Swift.Bool] = [:]
    }
}

extension Rule.Application.Allocations.Counting {
    var module: Swift.String { Swift.String(library.target.map { $0.isLetter || $0.isNumber ? $0 : "_" }) }

    var file: Swift.String {
        let test = Rule::Rule.Counted.Scratch.test(library.target)
        return "Tests/\(test)/\(test).swift"
    }

    var suite: Rule::Rule.Counted.Suite {
        .init(module: module, imports: imports, plan: plan)
    }

    /// The platform conditions its declarations are declared under, each once, in order.
    var conditions: [Swift.String] { Swift.Set(declarations.compactMap(\.condition)).sorted() }

    /// The public calls that do not exist on the platform of the count.
    var absent: Swift.Set<Swift.String> {
        Rule::Rule.Counted.Platform.absent(declarations.filter { $0.kind != .enumCase && !$0.stored }, decided: decided)
    }

    /// Whether the scratch package builds a test target for it.
    var live: Swift.Bool { !plan.calls.isEmpty || !written.isEmpty || !conditions.isEmpty }

    /// Each counted call: what it counts, its count, the count it expected, and whether it was written by hand.
    var results: [(call: Swift.String, count: Swift.Int, expected: Swift.Int, byHand: Swift.Bool)] {
        var results: [(call: Swift.String, count: Swift.Int, expected: Swift.Int, byHand: Swift.Bool)] = []
        let generated = Swift.Set(plan.calls.map(\.test))
        for call in plan.calls.sorted(by: { $0.declaration < $1.declaration }) {
            guard let count = counts[call.test] else { continue }
            results.append((call.declaration, count, call.expected, false))
        }
        for (name, count) in counts.sorted(by: { $0.key < $1.key }) where !generated.contains(name) {
            results.append((name, count, expected[name] ?? 0, true))
        }
        return results
    }

    /// Each public declaration no count covers, and why: what the generator could not write and a hand-written
    /// call does not name, what the compiler refused, and what stopped the run. A declaration that does not exist
    /// on the platform of the count is not among them.
    var uncounted: [(declaration: Swift.String, reason: Swift.String, message: Swift.String?)] {
        let absent = absent
        return everyUncounted.filter { !absent.contains($0.declaration) }
    }

    private var everyUncounted: [(declaration: Swift.String, reason: Swift.String, message: Swift.String?)] {
        let named = Swift.Set(counts.keys)
        var uncounted: [(declaration: Swift.String, reason: Swift.String, message: Swift.String?)] =
            plan.refusals.filter { !named.contains($0.declaration) }.map { ($0.declaration, $0.reason, $0.detail) }
        uncounted += refused.filter { !named.contains($0.declaration) }.map { ($0.declaration, "the compiler refused its call", $0.message) }
        uncounted += byHand.filter { !named.contains($0) }.map { ($0, "its hand-written call printed no count", nil) }
        uncounted += stopped.filter { !named.contains($0) }.map { ($0, "its call stopped the run", nil) }
        uncounted += plan.calls.filter { counts[$0.test] == nil && !named.contains($0.declaration) }.map {
            ($0.declaration, "its call printed no count", nil)
        }
        return uncounted
    }
}
