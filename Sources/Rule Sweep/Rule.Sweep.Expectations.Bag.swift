#if Command
    import Rule

    extension Rule.Sweep.Expectations {
        struct Bag: Sendable {
            let counts: [Word: Swift.Int]
            let total: Swift.Int

            init(_ words: [Word], hiding names: Swift.Set<Swift.String>) {
                counts = words.lazy.filter { !$0.isMark }.reduce(into: [:]) { $0[$1.hiding(names), default: 0] += 1 }
                total = counts.values.reduce(0, +)
            }
        }
    }

    extension Rule.Sweep.Expectations.Bag {
        func likeness(_ other: Self) -> Swift.Double {
            let sum = total + other.total
            guard sum > 0 else { return 0 }
            let shared = counts.reduce(0) { $0 + Swift.min($1.value, other.counts[$1.key] ?? 0) }
            return 2 * Swift.Double(shared) / Swift.Double(sum)
        }
    }
#endif
