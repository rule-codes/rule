#if Command
    internal import Product_Macro
    internal import Rule

    extension Rule.Limits {
        @Memberwise
        package struct Cost: Hashable, Sendable {
            package let wall: Swift.Duration
            package let processor: Swift.Duration
        }
    }

    extension Rule.Limits.Cost {
        package static func processor(_ times: Swift.String) -> Swift.Duration? {
            let fields = times.split(whereSeparator: \.isWhitespace).suffix(2).compactMap { Swift.Double($0) }
            guard fields.count == 2 else { return nil }
            return .milliseconds(Swift.Int(((fields[0] + fields[1]) * 1000).rounded()))
        }
    }
#endif
