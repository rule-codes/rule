#if Command
    internal import Rule

    extension Rule.Trap {
        struct Reach {
            var low: Swift.Int128?
            var high: Swift.Int128?
            var roots: Swift.Set<Swift.String>
        }
    }

    extension Rule.Trap.Reach {
        static var many: Swift.Int128 { 1 << 40 }

        var exact: Swift.Bool { low != nil && low == high }

        func clipped(_ type: Rule.Trap.Interval) -> Self {
            var clipped = self
            if let low { clipped.low = low > type.high ? nil : Swift.max(low, type.low) }
            if let high { clipped.high = high < type.low ? nil : Swift.min(high, type.high) }
            return clipped
        }

        func covers(_ type: Rule.Trap.Interval) -> Swift.Bool {
            guard let low, let high else { return false }
            return low <= type.low && high >= type.high
        }

        func leaves(_ type: Rule.Trap.Interval) -> Swift.Bool {
            (low.map { $0 < type.low } ?? false) || (high.map { $0 > type.high } ?? false)
        }

        func holds(_ value: Swift.Int128) -> Swift.Bool {
            guard let low, let high else { return low == value || high == value }
            return low <= value && value <= high
        }

        var negated: Self {
            func one(_ value: Swift.Int128?) -> Swift.Int128? { value.flatMap { $0 == .min ? nil : -$0 } }
            return .init(low: one(high), high: one(low), roots: roots)
        }

        func applying(_ sign: Swift.String, _ other: Self) -> Self? {
            guard roots.isDisjoint(with: other.roots) else { return nil }
            func one(_ left: Swift.Int128?, _ right: Swift.Int128?) -> Swift.Int128? {
                guard let left, let right else { return nil }
                let result = sign == "+" ? left.addingReportingOverflow(right) : left.subtractingReportingOverflow(right)
                return result.overflow ? nil : result.partialValue
            }
            let both = roots.union(other.roots)
            switch sign {
            case "+": return .init(low: one(low, other.low), high: one(high, other.high), roots: both)
            case "-": return .init(low: one(low, other.high), high: one(high, other.low), roots: both)

            case "*", "/":
                guard let low, let high, let first = other.low, let second = other.high,
                    let known = Rule.Trap.Interval(low, high).applying(sign, .init(first, second))
                else { return nil }
                return .init(low: known.low, high: known.high, roots: both)

            case "%":
                guard let low, let high, let by = other.low, by == other.high, by > 0, high >= by - 1 else { return nil }
                return .init(low: low <= 1 - by ? 1 - by : low >= 0 ? 0 : nil, high: by - 1, roots: roots)

            default: return nil
            }
        }
    }
#endif
