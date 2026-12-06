public import Rule_Model

extension Rule.Counted {
    /// The values and counted calls of one library target's suite, and the declarations it wrote no call for.
    public struct Plan: Sendable, Hashable {
        /// A `static let` of the suite: a value a call takes or is made on.
        public struct Value: Sendable, Hashable {
            public let name: Swift.String
            public let type: Swift.String
            public let expression: Swift.String
            /// The values its expression names.
            public let uses: [Swift.String]
        }

        /// One counted call: its test's name, the expression counted, the count expected, and the values it names.
        public struct Call: Sendable, Hashable {
            public let test: Swift.String
            public let expression: Swift.String
            public let expected: Swift.Int
            public let uses: [Swift.String]
            public let declaration: Swift.String
        }

        public var values: [Value]
        public var calls: [Call]
        public var refusals: [Refusal]

        public init(values: [Value], calls: [Call], refusals: [Refusal]) {
            self.values = values
            self.calls = calls
            self.refusals = refusals
        }

        /// The plan without the named values and calls, and without every call and value that names a removed value.
        public func removing(values removed: Swift.Set<Swift.String>, calls failed: Swift.Set<Swift.String>) -> Self {
            var gone = removed
            var changed = true
            while changed {
                changed = false
                for value in values where !gone.contains(value.name) && value.uses.contains(where: gone.contains) {
                    gone.insert(value.name)
                    changed = true
                }
            }
            let kept = calls.filter { !failed.contains($0.test) && !$0.uses.contains(where: gone.contains) }
            let named = Swift.Set(kept.flatMap(\.uses))
            var needed = named
            for value in values.reversed() where needed.contains(value.name) { needed.formUnion(value.uses) }
            return .init(
                values: values.filter { !gone.contains($0.name) && needed.contains($0.name) },
                calls: kept,
                refusals: refusals
            )
        }
    }
}
