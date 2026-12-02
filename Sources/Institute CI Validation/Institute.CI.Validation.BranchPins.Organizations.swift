public import Institute_CI_Model
public import Institute_Model

import struct Swift.String

extension Institute.CI.Validation.BranchPins {
    /// The organizations whose dependency URLs `[BRANCH-PIN-001]` judges: rule-codes.
    public struct Organizations: Sendable, Equatable {
        public let names: Set<String>

        public init(names: Set<String>) {
            self.names = names
        }

        /// rule-codes, the one organization of the fleet.
        public static let institute = Self(names: [Institute.organization])

        public func contains(_ name: String) -> Bool { names.contains(name) }
    }
}
