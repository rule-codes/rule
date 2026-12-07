public import Rule
public import Source_Profile

extension Rule.Source.Policy {
    public struct Configuration: Sendable {
        public let engine: Rule::Rule.Source.Engine.ID
        public let predicate: Rule::Rule.Source.Check.ID

        public init(
            engine: Rule::Rule.Source.Engine.ID,
            predicate: Rule::Rule.Source.Check.ID
        ) {
            self.engine = engine
            self.predicate = predicate
        }
    }
}
