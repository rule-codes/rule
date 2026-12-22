internal import Rule

extension Rule.Limits {
    package struct Cost: Hashable, Sendable {
        package let wall: Swift.Duration
        package let processor: Swift.Duration

        package init(wall: Swift.Duration, processor: Swift.Duration) {
            self.wall = wall
            self.processor = processor
        }
    }
}

extension Rule.Limits.Cost {
    package static func processor(_ times: Swift.String) -> Swift.Duration? {
        let fields = times.split(whereSeparator: \.isWhitespace).suffix(2).compactMap { Swift.Double($0) }
        guard fields.count == 2 else { return nil }
        return .milliseconds(Swift.Int(((fields[0] + fields[1]) * 1000).rounded()))
    }
}
