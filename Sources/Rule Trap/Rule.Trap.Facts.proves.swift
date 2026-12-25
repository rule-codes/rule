#if Command
    internal import Rule

    extension Rule.Trap.Facts {
        func proves(_ relation: Rule.Trap.Relation) -> Swift.Bool {
            switch relation {
            case .below(let low, let high):
                if isBelow(low, high) { return true }
                guard let first = span(low), let second = span(high) else { return false }
                return first.high < second.low

            case .most(let low, let high):
                if isAtMost(low, high) { return true }
                guard let first = span(low), let second = span(high) else { return false }
                return first.high <= second.low

            case .apart(let low, let high): return proves(.below(low, high)) || proves(.below(high, low))
            case .from(let key, let bound): return span(key).map { $0.low >= bound } ?? false

            case .upTo(let key, let bound):
                if let known = span(key), known.high <= bound { return true }
                return above(key).contains { span($0).map { $0.high <= bound } ?? false }
            }
        }

        func span(_ key: Swift.String) -> Rule.Trap.Interval? {
            if let number = Swift.Int128(key) { return .exactly(number) }
            return ranges[resolved(key)] ?? (key.hasSuffix(".count") ? .count : nil)
        }

        func above(_ key: Swift.String) -> Swift.Set<Swift.String> {
            var seen: Swift.Set<Swift.String> = []
            var waiting = [resolved(key)]
            while let next = waiting.popLast() {
                guard seen.insert(next).inserted else { continue }
                waiting.append(contentsOf: (below[next] ?? []).union(atMost[next] ?? []))
            }
            return seen
        }

        mutating func take(_ relation: Rule.Trap.Relation) {
            let whole = Rule.Trap.Interval(.min, .max)
            switch relation {
            case .below(let low, let high): set(low, below: high)
            case .most(let low, let high): set(low, atMost: high)

            case .apart(let low, let high):
                if isAtMost(low, high) { set(low, below: high) } else if isAtMost(high, low) { set(high, below: low) }

            case .from(let key, let bound):
                let known = span(key) ?? whole
                ranges[resolved(key)] = .init(Swift.max(known.low, bound), Swift.max(known.high, bound))

            case .upTo(let key, let bound):
                let known = span(key) ?? whole
                ranges[resolved(key)] = .init(Swift.min(known.low, bound), Swift.min(known.high, bound))
            }
        }

        mutating func fall(back before: Self, _ changed: Swift.Set<Swift.String>) {
            var kept = before
            kept.limits = limits
            kept.fresh = fresh
            kept.touched = touched
            kept.forget(changed)
            self = kept
        }

        func untouched(_ key: Swift.String) -> Swift.Bool {
            !touched.contains { key == $0 || key.hasPrefix("\($0).") || $0.hasPrefix("\(key).") }
        }

        func relations(where kept: (Swift.String) -> Swift.Bool) -> Swift.Set<Rule.Trap.Relation> {
            var relations: Swift.Set<Rule.Trap.Relation> = []
            for (low, bounds) in below where kept(low) {
                for high in bounds where kept(high) { relations.insert(.below(low, high)) }
            }
            for (low, bounds) in atMost where kept(low) {
                for high in bounds where kept(high) && low != high { relations.insert(.most(low, high)) }
            }
            for (key, range) in ranges where kept(key) && Swift.Int128(key) == nil && !(key.hasSuffix(".count") && range == .count) {
                if range.low > .min { relations.insert(.from(key, range.low)) }
                if range.high < .max { relations.insert(.upTo(key, range.high)) }
            }
            return relations
        }
    }
#endif
