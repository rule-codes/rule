package import Rule
package import Source_Profile

extension Rule.Source.Policy {
    package struct Configuration: Sendable {
        package let engine: Rule::Rule.Source.Engine.ID
        package let predicate: Rule::Rule.Source.Check.ID

        package init(
            engine: Rule::Rule.Source.Engine.ID,
            predicate: Rule::Rule.Source.Check.ID
        ) {
            self.engine = engine
            self.predicate = predicate
        }
    }
}
