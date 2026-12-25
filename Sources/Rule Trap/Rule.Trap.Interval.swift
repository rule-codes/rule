#if Command
    internal import Rule

    extension Rule.Trap {
        package struct Interval: Sendable, Hashable {
            package var low: Swift.Int128
            package var high: Swift.Int128

            package init(_ low: Swift.Int128, _ high: Swift.Int128) {
                self.low = low
                self.high = high
            }
        }
    }

    extension Rule.Trap.Interval {
        static var bound: Swift.Int128 { 1 << 56 }

        static var count: Self { .init(0, bound) }

        static func exactly(_ value: Swift.Int128) -> Self { .init(value, value) }

        static func of(type mangled: Swift.String) -> Self? {
            var name = mangled[...]
            guard name.hasPrefix("$s") else { return nil }
            name = name.dropFirst(2)
            while name.hasSuffix("z") || name.hasSuffix("D") { name = name.dropLast() }
            switch name {
            case "Si", "s5Int64V": return .init(Swift.Int128(Swift.Int64.min), Swift.Int128(Swift.Int64.max))
            case "Su", "s6UInt64V": return .init(0, Swift.Int128(Swift.UInt64.max))
            case "s4Int8V": return .init(-128, 127)
            case "s5UInt8V": return .init(0, 255)
            case "s5Int16V": return .init(-32768, 32767)
            case "s6UInt16V": return .init(0, 65535)
            case "s5Int32V": return .init(Swift.Int128(Swift.Int32.min), Swift.Int128(Swift.Int32.max))
            case "s6UInt32V": return .init(0, Swift.Int128(Swift.UInt32.max))
            case "s6Int128V": return .init(Swift.Int128.min, Swift.Int128.max)
            case "s7UInt128V": return .init(0, Swift.Int128.max)
            case "s8DurationV": return .init(Swift.Int128.min, Swift.Int128.max)
            default: return nil
            }
        }

        static func sum(_ left: Swift.Int128, _ right: Swift.Int128) -> Swift.Int128 {
            let result = left.addingReportingOverflow(right)
            return result.overflow ? right < 0 ? .min : .max : result.partialValue
        }

        static func opposite(_ value: Swift.Int128) -> Swift.Int128 {
            value == .min ? .max : -value
        }

        func masked(_ sign: Swift.String, _ other: Self) -> Self? {
            guard low == high, other.low == other.high else { return nil }
            switch sign {
            case "&": return .exactly(low & other.low)
            case "|": return .exactly(low | other.low)
            case "^": return .exactly(low ^ other.low)
            default: return nil
            }
        }

        var width: Swift.UInt128 {
            low <= high ? Swift.UInt128(truncatingIfNeeded: high) &- Swift.UInt128(truncatingIfNeeded: low) : 0
        }

        func within(_ other: Self) -> Swift.Bool {
            low >= other.low && high <= other.high
        }

        func clipped(_ other: Self) -> Self {
            let least = Swift.min(Swift.max(low, other.low), other.high)
            return .init(least, Swift.max(least, Swift.min(high, other.high)))
        }

        func joined(_ other: Self) -> Self {
            .init(Swift.min(low, other.low), Swift.max(high, other.high))
        }

        func applying(_ sign: Swift.String, _ other: Self) -> Self? {
            let pairs = [(low, other.low), (low, other.high), (high, other.low), (high, other.high)]
            func over(_ operation: (Swift.Int128, Swift.Int128) -> (partialValue: Swift.Int128, overflow: Swift.Bool)) -> Self? {
                var values: [Swift.Int128] = []
                for (left, right) in pairs {
                    let result = operation(left, right)
                    guard !result.overflow else { return nil }
                    values.append(result.partialValue)
                }
                return .init(values.min() ?? 0, values.max() ?? 0)
            }
            switch sign {
            case "+": return over { $0.addingReportingOverflow($1) }
            case "-": return over { $0.subtractingReportingOverflow($1) }
            case "*": return over { $0.multipliedReportingOverflow(by: $1) }

            case "/":
                guard other.low > 0 || other.high < -1 else { return nil }
                return over { $0.dividedReportingOverflow(by: $1) }

            case "%":
                guard other.low > 0 || other.high < -1 else { return nil }
                let limit = Swift.max(other.high, Self.opposite(other.low)) - 1
                return .init(low >= 0 ? 0 : -limit, low >= 0 ? Swift.min(high, limit) : limit)

            default: return nil
            }
        }
    }
#endif
