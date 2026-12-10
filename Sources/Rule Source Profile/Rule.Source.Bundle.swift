public import Lint
public import Linter
internal import Linter_Primitives_Rules
internal import Linter_Product_Rules
internal import Linter_Rule_Rules
internal import Linter_Standards_Rules
public import Rule
public import Rule_Source_Policy
public import Source_Measurement

extension Rule::Rule.Source.Bundle {
    /// The baked rule configurations of the bundle.
    public var configurations: [Lint.Rule.Configuration] {
        switch self {
        case .standards: Lint.Rule.Bundle.standards
        case .rule: Lint.Rule.Bundle.rule
        case .primitives: Lint.Rule.Bundle.primitives
        case .product: Lint.Rule.Bundle.product
        }
    }

    /// All baked bundles keyed by their baked identifier.
    public static func bundles(
        environment _: [Swift.String: Swift.String]
    ) -> [Lint.Rule.Bundle.Baked: [Lint.Rule.Configuration]] {
        [
            "standards": Self.standards.configurations,
            "rule": Self.rule.configurations,
            "primitives": Self.primitives.configurations,
            "product": Self.product.configurations,
        ]
    }

    /// The rules of the bundle, read from the bundle the runner bakes: every entry of it, sorted by id. The
    /// runner accepts a profile only when it names exactly these.
    public var rules: [Rule::Rule.Source.Check.ID] {
        configurations.map(\.rule.id.underlying).sorted().map {
            .init(engine: .init("swift-linter"), token: $0)
        }
    }
}
