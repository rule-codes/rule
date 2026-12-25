#if Command
    package import Rule

    extension Rule.Trap {
        struct Facts {
            var ranges: [Swift.String: Interval] = [:]
            var below: [Swift.String: Swift.Set<Swift.String>] = [:]
            var atMost: [Swift.String: Swift.Set<Swift.String>] = [:]
            var present: Swift.Set<Swift.String> = []
            var aliases: [Swift.String: Swift.String] = [:]
            var fresh: Swift.Set<Swift.String> = []
            var open: [Swift.String: Swift.String] = [:]
            var made: [Swift.String: Rule.Trap.Node] = [:]
            var limits: [Swift.String: Rule.Trap.Limit] = [:]
            var reaches: [Swift.String: Rule.Trap.Reach] = [:]
            var path: Swift.Set<Swift.String>? = []
            var touched: Swift.Set<Swift.String> = []
            var unless: Swift.Set<Rule.Trap.Relation>?
        }
    }

    extension Rule.Trap.Facts {
        func resolved(_ key: Swift.String) -> Swift.String {
            aliases[key] ?? key
        }

        func isBelow(_ key: Swift.String, _ bound: Swift.String) -> Swift.Bool {
            reaches(resolved(key), resolved(bound), strict: true)
        }

        func isAtMost(_ key: Swift.String, _ bound: Swift.String) -> Swift.Bool {
            isBelow(key, bound) || resolved(key) == resolved(bound) || Self.starts(resolved(key), before: resolved(bound)) || reaches(resolved(key), resolved(bound), strict: false)
        }

        private func reaches(_ key: Swift.String, _ bound: Swift.String, strict: Swift.Bool) -> Swift.Bool {
            var seen: Swift.Set<Swift.String> = []
            var waiting = [(key, false)]
            while let (next, passed) = waiting.popLast() {
                if next == bound, passed || !strict, next != key || passed { return true }
                guard seen.insert("\(next) \(passed)").inserted else { continue }
                for lower in below[next] ?? [] { waiting.append((lower, true)) }
                for lower in atMost[next] ?? [] { waiting.append((lower, passed)) }
            }
            return false
        }

        private static func starts(_ key: Swift.String, before bound: Swift.String) -> Swift.Bool {
            key.hasSuffix(".startIndex") && bound.hasSuffix(".endIndex") && key.dropLast(".startIndex".count) == bound.dropLast(".endIndex".count)
        }

        mutating func set(_ key: Swift.String, below bound: Swift.String) {
            below[resolved(key), default: []].insert(resolved(bound))
        }

        mutating func set(_ key: Swift.String, atMost bound: Swift.String) {
            atMost[resolved(key), default: []].insert(resolved(bound))
        }

        static func uses(_ node: Rule.Trap.Node, _ name: Swift.String) -> Swift.Bool {
            node.kind == "declref_expr" && node.reference?.name == name || node.children.contains { uses($0, name) }
        }

        mutating func shadow(_ names: Swift.Set<Swift.String>) {
            touched.formUnion(names)
            for name in names {
                open[name] = nil
                reaches[name] = nil
                made = made.filter { $0.key != name && !Self.uses($0.value, name) }
                limits = limits.filter { $0.key != name && !$0.key.hasPrefix("\(name).") }
            }
        }

        mutating func forget(_ changed: Swift.Set<Swift.String>, fresh: Swift.Bool = false) {
            guard !changed.isEmpty else { return }
            touched.formUnion(changed)
            func gone(_ key: Swift.String) -> Swift.Bool {
                !fresh && key.contains("()") || changed.contains { key == $0 || key.hasPrefix("\($0).") || key.hasPrefix("\($0)+") || key.hasPrefix("\($0)-") }
            }
            ranges = ranges.filter { !gone($0.key) }
            present = present.filter { !gone($0) }
            aliases = aliases.filter { !gone($0.key) && !gone($0.value) }
            below = below.filter { !gone($0.key) }.mapValues { $0.filter { !gone($0) } }
            atMost = atMost.filter { !gone($0.key) }.mapValues { $0.filter { !gone($0) } }
        }
    }
#endif
