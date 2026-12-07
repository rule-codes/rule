internal import Lint
internal import Linter_Primitives_Rules
internal import Linter_Product_Rules
internal import Linter_Rule_Rules
internal import Linter_Standards_Rules
public import Rule_Model
public import Rule_Source_Policy
public import Source_Measurement

extension Rule_Model::Rule.Source.Bundle {
    /// The rules of the bundle, read from the bundle the runner bakes: every entry of it, sorted by id. The
    /// runner accepts a profile only when it names exactly these.
    public var rules: [Rule_Model::Rule.Source.Rule.ID] {
        let baked: [Lint.Rule.Configuration]
        switch self {
        case .standards: baked = Lint.Rule.Bundle.standards
        case .rule: baked = Lint.Rule.Bundle.rule
        case .primitives: baked = Lint.Rule.Bundle.primitives
        case .product: baked = Lint.Rule.Bundle.product
        }
        return baked.map(\.rule.id.underlying).sorted().map {
            .init(engine: .init("swift-linter"), token: $0)
        }
    }
}
