package import Rule

extension Rule.Counted.Outcome {
    package struct Grown: Sendable, Hashable {
        package struct Amounts: Sendable, Hashable {
            package let calls: Swift.Int
            package let bytes: Swift.Int

            package init(calls: Swift.Int, bytes: Swift.Int) {
                self.calls = calls
                self.bytes = bytes
            }
        }

        package let size: Swift.Int
        package let small: Amounts
        package let large: Amounts

        package init(size: Swift.Int, small: Amounts, large: Amounts) {
            self.size = size
            self.small = small
            self.large = large
        }
    }
}
