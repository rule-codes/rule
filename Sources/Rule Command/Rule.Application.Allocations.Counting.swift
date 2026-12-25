#if Command
    package import Rule
    import Rule_Counted
    internal import Package

    extension Rule.Application.Allocations {
        struct Counting {
            let library: Rule::Rule.Counted.Manifest.Library
            var plan: Rule::Rule.Counted.Plan
            let declared: Swift.Int
            var written: [Swift.String]
            var byHand: [Swift.String] = []
            var imports: [Swift.String] = []
            var guarded: [Swift.String] = []
            var passed: [Swift.String] = []
            var modules: Swift.Set<Swift.String> = []
            var foreign: [(product: Swift.String, location: Swift.String)] = []
            var broken: Swift.String?
            var refused: [(declaration: Swift.String, message: Swift.String)] = []
            var stopped: [Swift.String] = []
            var timedOut: [Swift.String] = []
            var threw: [Swift.String] = []
            var limit = Rule::Rule.Counted.Suite.limit
            var counts: [Swift.String: Swift.Int] = [:]
            var expected: [Swift.String: Swift.Int] = [:]
            var grown: [Swift.String: Rule::Rule.Counted.Outcome.Grown] = [:]
            var unmeasured: [(declaration: Swift.String, reason: Swift.String)] = []
            var declarations: [Rule::Rule.Counted.Declaration] = []
            var decided: [Swift.String: Swift.Bool] = [:]
            var entries: [Swift.String: Swift.String] = [:]
            var types = Rule::Rule.Counted.Types()
            var recorded: Swift.Set<Swift.String> = []
            var shadowed: [Swift.String] = []
            var unnamed = false
            var spent: Swift.Set<Swift.String> = []
        }
    }

    extension Rule.Application.Allocations.Counting {
        init(
            library: Rule::Rule.Counted.Manifest.Library,
            declarations: [Rule::Rule.Counted.Declaration],
            types: Rule::Rule.Counted.Types,
            written: [Swift.String],
            recorded: Swift.Set<Swift.String>,
            spent: Swift.Set<Swift.String> = []
        ) {
            var plan = Rule::Rule.Counted.plan(declarations, types: types, spent: spent)
            let entries = Rule::Rule.Counted.entries(recorded: recorded, in: declarations)
            let named = Swift.Set(entries.values)
            let byHand = plan.calls.filter { named.contains($0.declaration) }
            plan = plan.removing(values: [], calls: Swift.Set(byHand.map(\.test)))
            self.init(
                library: library,
                plan: plan,
                declared: declarations.count { $0.kind != .enumCase && !$0.stored },
                written: written
            )
            self.declarations = declarations
            self.entries = entries
            self.byHand = Swift.Array(Swift.Set(byHand.map(\.declaration))).sorted()
            self.types = types
            self.recorded = recorded
            self.spent = spent
        }

        mutating func replan(knowing more: Rule::Rule.Counted.Types) {
            var types = self.types
            types.merge(more)
            var again = planned(knowing: types, spent: spent)
            again.imports = imports
            again.guarded = guarded
            again.passed = passed
            again.modules = modules
            again.foreign = foreign
            again.limit = limit
            self = again
        }

        private func planned(knowing types: Rule::Rule.Counted.Types, spent: Swift.Set<Swift.String>) -> Self {
            .init(library: library, declarations: declarations, types: types, written: written, recorded: recorded, spent: spent)
        }

        private mutating func replan(without maker: Swift.String) {
            let kept = Swift.Set(plan.calls.map(\.test) + plan.growth.map(\.test))
            let before = planned(knowing: types, spent: spent).plan
            let dropped = Swift.Set(before.calls.map(\.test) + before.growth.map(\.test)).subtracting(kept)
            spent.insert(maker)
            plan = planned(knowing: types, spent: spent).plan.removing(values: [], calls: dropped)
        }

        mutating func take(counted: [Swift.String: Swift.Int], expected: [Swift.String: Swift.Int]) {
            counts = [:]
            self.expected = [:]
            for (name, count) in counted { counts[entries[name] ?? name] = count }
            for (name, value) in expected { self.expected[entries[name] ?? name] = value }
        }
    }

    extension Rule.Application.Allocations.Counting {
        var module: Swift.String { Package::Package.Module(of: library.target).name }

        var file: Swift.String {
            let test = Rule::Rule.Counted.Scratch.test(library.target)
            return "Tests/\(test)/\(test).swift"
        }

        var suite: Rule::Rule.Counted.Suite {
            .init(module: module, imports: imports, guarded: guarded + plan.imports, plan: plan, shadowed: shadowed, limit: limit)
        }

        var names: Swift.String {
            Rule::Rule.Counted.Suite.names(shadowed, module: module, imports: imports, guarded: guarded + plan.imports)
        }

        var conditions: [Swift.String] { Swift.Set(declarations.compactMap(\.condition)).sorted() }

        var absent: Swift.Set<Swift.String> {
            Rule::Rule.Counted.Platform.absent(entries: declarations.filter { $0.kind != .enumCase && !$0.stored }, decided: decided)
        }

        var live: Swift.Bool { !plan.calls.isEmpty || !written.isEmpty || !conditions.isEmpty }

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

        var growth: [(call: Swift.String, grown: Rule::Rule.Counted.Outcome.Grown)] {
            plan.growth.compactMap { call in
                grown[call.test].map { (call.declaration, $0) }
            }.sorted { $0.call < $1.call }
        }

        var uncounted: [(declaration: Swift.String, reason: Swift.String, message: Swift.String?)] {
            let absent = absent
            return everyUncounted.filter { !absent.contains($0.declaration) }
        }

        var failures: [Swift.String] {
            if let broken { return ["the hand-written file of \(library.target) does not compile: \(broken)"] }
            return uncounted.filter { $0.reason == Rule::Rule.Counted.Refusal.silent }.map {
                "the hand-written counted call for \($0.declaration) printed no count"
            }
        }

        private var everyUncounted: [(declaration: Swift.String, reason: Swift.String, message: Swift.String?)] {
            let named = Swift.Set(counts.keys)
            let lost = Swift.Set(byHand).union(entries.values).subtracting(named)
            let done = named.union(lost)
            var uncounted: [(declaration: Swift.String, reason: Swift.String, message: Swift.String?)] =
                plan.refusals.filter { !done.contains($0.declaration) }.map { ($0.declaration, $0.reason, $0.detail) }
            uncounted += refused.filter { !done.contains($0.declaration) }.map {
                ($0.declaration, Rule::Rule.Counted.Refusal.reason(refused: $0.message), $0.message)
            }
            let why = broken == nil ? Rule::Rule.Counted.Refusal.silent : Rule::Rule.Counted.Refusal.unbuilt
            uncounted += lost.sorted().map { ($0, why, broken) }
            uncounted += timedOut.filter { !done.contains($0) }.map { ($0, Rule::Rule.Counted.Refusal.timedOut, nil) }
            uncounted += threw.filter { !done.contains($0) }.map { ($0, Rule::Rule.Counted.Refusal.threw, nil) }
            uncounted += stopped.filter { !done.contains($0) }.map { ($0, Rule::Rule.Counted.Refusal.stopped, nil) }
            uncounted += plan.calls.filter { counts[$0.test] == nil && !done.contains($0.declaration) }.map {
                ($0.declaration, Rule::Rule.Counted.Refusal.unprinted, nil)
            }
            return uncounted
        }
    }

    extension Rule.Application.Allocations.Counting {
        mutating func take(ambiguous names: Swift.Set<Swift.String>) -> Swift.Bool {
            let new = names.subtracting(shadowed)
            guard !unnamed, !new.isEmpty else { return false }
            shadowed = (shadowed + new).sorted()
            return true
        }

        mutating func take(unnamed output: Swift.String) -> Swift.Bool {
            guard !shadowed.isEmpty, Rule::Rule.Counted.Outcome.unnamed(output, test: Rule::Rule.Counted.Scratch.test(library.target)) else { return false }
            shadowed = []
            unnamed = true
            return true
        }

        mutating func take(trapped value: Swift.String) -> Swift.Bool {
            guard let trapped = plan.values.first(where: { $0.name == value }) else { return false }
            if let maker = trapped.maker {
                replan(without: maker)
                return true
            }
            let before = plan
            plan = plan.removing(values: [value], calls: [])
            let calls = Swift.Set(plan.calls.map(\.test))
            let growth = Swift.Set(plan.growth.map(\.test))
            threw += before.calls.filter { !calls.contains($0.test) }.map(\.declaration)
            unmeasured += before.growth.filter { !growth.contains($0.test) }.map { ($0.declaration, Rule::Rule.Counted.Refusal.threw) }
            return true
        }

        mutating func take(stopped test: Swift.String) -> Swift.Bool {
            let growth = plan.growth.filter { $0.test == test }
            guard !growth.isEmpty else { return false }
            unmeasured += growth.map { ($0.declaration, Rule::Rule.Counted.Refusal.stopped) }
            plan = plan.removing(values: [], calls: [test])
            return true
        }

        mutating func take(timedOut tests: Swift.Set<Swift.String>) -> [Swift.String] {
            guard !tests.isEmpty else { return [] }
            let calls = plan.calls.filter { tests.contains($0.test) }
            let growth = plan.growth.filter { tests.contains($0.test) }
            timedOut += calls.map(\.declaration)
            unmeasured += growth.map { ($0.declaration, Rule::Rule.Counted.Refusal.timedOut) }
            plan = plan.removing(values: [], calls: tests)
            let known = Swift.Set(calls.map(\.test) + growth.map(\.test))
            return tests.subtracting(known).sorted()
        }
    }
#endif
