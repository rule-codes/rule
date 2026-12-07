public import Lint
internal import Linter_Rule_Rules
internal import Rule_Linter_Rule_Naming
internal import Rule_Linter_Rule_Product

extension Lint.Rule.Bundle {
    /// The rules of a product (an app, a server, a command line, a web client, an instance, a host repository), as the
    /// architecture of coenttb, census and rule.codes products states them: the rule bundle and the product
    /// rules. `rule codes lint` lints a repository that states `class: product` with it.
    public static let product: [Lint.Rule.Configuration] =
        Lint.Rule.Bundle.rule
        + [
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
        ].`skipping deprecated`
}
