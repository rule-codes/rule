internal import Institute_Linter_Rule_Product
public import Lint
internal import Linter_Rules

extension Lint.Rule.Bundle {
    /// The rules of a product (an app, a server, a command line, a web client, an instance, a host repository), as the
    /// architecture of coenttb, census and rule.codes products states them: the universal tier and the product rules.
    /// A product's own lint composes this bundle with whatever else it holds to.
    public static let product: [Lint.Rule.Configuration] =
        Lint.Rule.Bundle.universal + [
            .enable(.`heavy dependency`),
            .enable(.`core import`),
            .enable(.`nested package`),
            .enable(.`client contract`),
            .enable(.`word outside words`),
            .enable(.`ambient input`),
            .enable(.`layer import`),
            .enable(.`main actor in root`),
            .enable(.`product isolation`),
            .enable(.`notification center`),
            .enable(.`markup as text`),
        ]
}
