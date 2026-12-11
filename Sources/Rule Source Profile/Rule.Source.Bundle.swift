internal import GitHub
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
    public var configurations: [Lint.Rule.Configuration] {
        switch self {
        case .standards: Lint.Rule.Bundle.standards
        case .rule: Lint.Rule.Bundle.rule
        case .primitives: Lint.Rule.Bundle.primitives
        case .product: Lint.Rule.Bundle.product
        }
    }

    public static func bundles(
        environment: [Swift.String: Swift.String]
    ) -> [Lint.Rule.Bundle.Baked: [Lint.Rule.Configuration]] {
        let standing = Rule::Rule.Repository.Standing(environment: { environment[$0] })
        let repository = environment[Rule::Rule.Repository.Coordinate.variable]
            .flatMap { GitHub.Repository.Slug($0) }
            .flatMap { Rule::Rule.Repository.Coordinate($0, kind: Rule::Rule.Kind(name: standing.kind)) }
        func located(_ bundle: Self) -> [Lint.Rule.Configuration] {
            bundle.configurations.located(in: repository, public: standing.published, fork: standing.kind == "fork")
        }
        return [
            "standards": located(.standards),
            "rule": located(.rule),
            "primitives": located(.primitives),
            "product": located(.product),
        ]
    }

    public var rules: [Rule::Rule.Source.Check.ID] {
        configurations.map(\.rule.id.underlying).sorted().map {
            .init(engine: .init("swift-linter"), token: $0)
        }
    }
}
