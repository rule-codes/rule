import Product_Macro
package import Rule
package import Source_Profile
import Lint_Place

extension Rule.Source.Policy {
    @Memberwise
    package struct Lint: Sendable {
        package let document: Document
        package let rules: [Rule::Rule.Source.Check.ID]
        package let correctable: [Rule::Rule.Source.Check.ID]
    }
}
