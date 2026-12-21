public import Lint
internal import Linter_Rule_Scope
internal import Rule
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `contract home` = Lint.Rule(
        id: "contract home",
        default: .warning,
        controls: [
            .init(
                id: "contract home without a package",
                source: "extension Licensing.Checkout {\n    public init(stripe: Stripe.Client) {}\n}",
                path: "Sources/Rule Codes Checkout/Checkout.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "contract home test",
                source: "extension Licensing.Checkout {\n    public init(stripe: Stripe.Client) {}\n}",
                path: "Tests/Rule Codes Checkout Tests/Checkout.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard let sources = ManifestPackageSources.of(source),
                let owner = sources.target(containing: ManifestPackageSources.relative(source)),
                owner.kind == .regular
            else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let places = `Contract Home`.Places(graph: sources.graph, target: owner)
            guard !places.contracts.isEmpty, !places.vendors.isEmpty else {
                return Lint.Rule.Observation(findings: [], coverage: .measured)
            }
            let findings = Lint.Syntax.collect(ExtensionDeclSyntax.self, in: source.tree).flatMap { node in
                places.answers(in: node).map { answer in
                    source.record(
                        at: answer.position,
                        severity: severity,
                        identifier: "contract home",
                        message: "[contract home] [R14]: the answer of a rule-codes contract over a vendor lives in "
                            + "that vendor's interface package. `\(answer.type)` of `\(answer.contract)` over "
                            + "`\(answer.vendor)` belongs in `\(Rule.interfaces)/\(answer.vendor)`, behind a trait "
                            + "named for `\(answer.contract)`; `\(owner.name)` does not hold it. Move the "
                            + "extension there."
                    )
                }
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}
