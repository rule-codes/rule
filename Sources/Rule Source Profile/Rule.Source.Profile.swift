public import Rule_Model
public import Rule_Source_Policy
public import Source_Measurement
import Source_Profile

extension Rule_Model::Rule.Source {
    public struct Profile: Sendable {
        public let policy: Rule.Source.Policy

        public init(
            policy: Rule.Source.Policy = .current
        ) {
            self.policy = policy
        }

        public func rules(
            for bundle: Rule.Source.Bundle
        ) -> [Source_Measurement::Source.Rule.ID] {
            policy.linterRules(for: bundle)
        }
    }
}
