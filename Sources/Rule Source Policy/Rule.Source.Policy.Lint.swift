package import Rule
package import Source_Profile

extension Rule.Source.Policy {
    package struct Lint: Sendable {
        package let document: Document
        package let rules: [Rule::Rule.Source.Check.ID]
        package let correctable: [Rule::Rule.Source.Check.ID]

        package init(
            document: Document,
            rules: [Rule::Rule.Source.Check.ID],
            correctable: [Rule::Rule.Source.Check.ID]
        ) {
            self.document = document
            self.rules = rules
            self.correctable = correctable
        }
    }
}
