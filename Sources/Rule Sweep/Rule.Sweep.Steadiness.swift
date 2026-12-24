#if Command
    package import JSON
    internal import Rule
    package import Sweep

    extension Rule.Sweep {
        package struct Steadiness: Swift.Sendable, Swift.Equatable {
            private(set) var entries: [Swift.String: Entry] = [:]
        }
    }

    extension Rule.Sweep.Steadiness {
        package init(lines: [JSON]) {
            self.init()
            for line in lines {
                guard var entry = Entry(line) else { continue }
                if let other = entries[entry.name], other.inputs == entry.inputs { entry.unite(other) }
                entries[entry.name] = entry
            }
        }

        package var lines: [JSON] {
            entries.values.sorted { $0.name < $1.name }.map(\.json)
        }

        package mutating func settle(_ result: Sweep::Sweep.Result) -> Sweep::Sweep.Result {
            let name = "\(result.owner)/\(result.name)"
            let earlier = entries[name]
            let attempts = result.attempts ?? []
            let trailing = Rule.Sweep.Outage.trailing(attempts)
            var entry = earlier ?? Entry(name: name)
            if result.origin == nil, !attempts.isEmpty { entry.outages = trailing == attempts.count ? entry.outages + trailing : trailing }
            guard result.state == .green || result.state == .red, let measurement = result.measurement, !measurement.outside.contains("@unresolved") else {
                if earlier != nil || entry.outages > 0 { entries[name] = entry }
                return result
            }
            let inputs = [measurement.content, measurement.beneath, measurement.outside]
            if entry.inputs != inputs { entry.forget() }
            if entry.key != measurement.key { entry.start(measurement.key, inputs: inputs) }
            entry.failed.formUnion(attempts.filter { !$0.kind.isOutside }.flatMap { $0.tests ?? [] })
            entry.unstable.formUnion(result.unstable ?? [])
            if result.state == .green { entry.passed = true }
            if entry.passed { entry.unstable.formUnion(entry.failed) }
            entries[name] = entry
            return result.unstable(entry.unstable.sorted())
        }

        package func outage(among heads: Swift.Set<Swift.String>) -> Swift.String? {
            let names = entries.values.filter { $0.outages >= Rule.Sweep.Outage.most && (heads.isEmpty || heads.contains($0.name)) }.map(\.name).sorted()
            guard !names.isEmpty else { return nil }
            let more = names.count > 10 ? " and \(names.count - 10) more" : ""
            return "the machine or the network failed \(Rule.Sweep.Outage.most) times in a row or more for \(names.prefix(10).joined(separator: ", "))\(more)"
        }
    }

    extension Sweep::Sweep.Result {
        package func unstable(_ tests: [Swift.String]) -> Self {
            guard !tests.isEmpty else { return self }
            var result = self
            result.unstable = tests
            let mark = "unstable: \(tests.joined(separator: ", ")) failed and passed on the same content"
            if !detail.hasPrefix("unstable: ") {
                result.detail = state == .green ? mark : "\(mark)\n\(detail)"
            }
            result.state = .red
            return result
        }

        package func naming(_ unpassed: [Sweep::Sweep.Unpassed]) -> Self {
            guard owner == Rule.forks, [.green, .red].contains(state) else { return self }
            var result = self
            result.unpassed = unpassed
            return result
        }

        package var failedFirst: Swift.Bool {
            guard origin == nil, let attempts, attempts.count > 1 else { return false }
            return attempts.dropLast().contains { [.failed, .limit, .memory, .crashed].contains($0.kind) }
        }
    }
#endif
