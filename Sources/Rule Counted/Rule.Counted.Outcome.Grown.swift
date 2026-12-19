internal import Rule

extension Rule.Counted.Outcome {
    package struct Grown: Sendable, Hashable {
        package let size: Swift.Int
        package let small: Swift.Int
        package let large: Swift.Int

        package init(size: Swift.Int, small: Swift.Int, large: Swift.Int) {
            self.size = size
            self.small = small
            self.large = large
        }
    }
}
