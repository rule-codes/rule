#if Command
    package import Lint
    package import Lint_Place
    internal import Linter
    internal import Linter_Product_Rules
    internal import Linter_Rule_Rules
    package import Rule
    package import Rule_Source_Policy
    package import Source_Measurement

    extension Rule::Rule.Source.Bundle {
        package var configurations: [Lint.Rule.Configuration] {
            switch self {
            case .rule: Lint.Rule.Bundle.rule
            case .product: Lint.Rule.Bundle.product
            }
        }

        package static var asked: Swift.Set<Swift.String> {
            Swift.Set(Lint.Rule.Bundle.asked.map(\.underlying))
        }

        package static func bundles(
            environment: [Swift.String: Swift.String]
        ) -> [Lint.Rule.Bundle.Baked: [Lint.Rule.Configuration]] {
            let standing = Rule::Rule.Repository.Standing(environment: { environment[$0] })
            let repository = environment[Rule::Rule.Repository.Coordinate.variable]
                .flatMap { Rule.Repository.Slug($0) }
                .flatMap { Rule::Rule.Repository.Coordinate($0, kind: Rule::Rule.Kind(name: standing.kind)) }
            func located(_ bundle: Self) -> [Lint.Rule.Configuration] {
                bundle.configurations.located(in: repository, standing: standing)
            }
            return [
                "rule": located(.rule),
                "product": located(.product),
            ]
        }

        package var rules: [Rule::Rule.Source.Check.ID] {
            configurations.map(\.rule.id.underlying).sorted().map {
                .init(engine: .init("swift-linter"), token: $0)
            }
        }
    }
#endif
