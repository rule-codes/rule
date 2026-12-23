#if Command
    package import Rule

    extension Rule.Trap {
        struct Facts {
            var ranges: [Swift.String: Interval] = [:]
            var below: [Swift.String: Swift.Set<Swift.String>] = [:]
            var atMost: [Swift.String: Swift.Set<Swift.String>] = [:]
            var present: Swift.Set<Swift.String> = []
            var aliases: [Swift.String: Swift.String] = [:]
        }
    }

    extension Rule.Trap.Facts {
        func resolved(_ key: Swift.String) -> Swift.String {
            aliases[key] ?? key
        }

        func isBelow(_ key: Swift.String, _ bound: Swift.String) -> Swift.Bool {
            below[resolved(key)]?.contains(resolved(bound)) ?? false
        }

        func isAtMost(_ key: Swift.String, _ bound: Swift.String) -> Swift.Bool {
            isBelow(key, bound) || resolved(key) == resolved(bound) || (atMost[resolved(key)]?.contains(resolved(bound)) ?? false)
        }

        mutating func set(_ key: Swift.String, below bound: Swift.String) {
            below[resolved(key), default: []].insert(resolved(bound))
        }

        mutating func set(_ key: Swift.String, atMost bound: Swift.String) {
            atMost[resolved(key), default: []].insert(resolved(bound))
        }

        mutating func forget(_ changed: Swift.Set<Swift.String>) {
            guard !changed.isEmpty else { return }
            func gone(_ key: Swift.String) -> Swift.Bool {
                changed.contains { key == $0 || key.hasPrefix("\($0).") || key.hasPrefix("\($0)+") || key.hasPrefix("\($0)-") }
            }
            ranges = ranges.filter { !gone($0.key) }
            present = present.filter { !gone($0) }
            aliases = aliases.filter { !gone($0.key) && !gone($0.value) }
            below = below.filter { !gone($0.key) }.mapValues { $0.filter { !gone($0) } }
            atMost = atMost.filter { !gone($0.key) }.mapValues { $0.filter { !gone($0) } }
        }
    }
#endif
