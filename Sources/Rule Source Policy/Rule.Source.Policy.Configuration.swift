public import Rule_Model
public import Source_Profile

extension Rule.Source.Policy {
    public struct Configuration: Sendable {
        public let engine: Rule_Model::Rule.Source.Engine.ID
        public let predicate: Rule_Model::Rule.Source.Rule.ID

        public init(
            engine: Rule_Model::Rule.Source.Engine.ID,
            predicate: Rule_Model::Rule.Source.Rule.ID
        ) {
            self.engine = engine
            self.predicate = predicate
        }
    }
}
