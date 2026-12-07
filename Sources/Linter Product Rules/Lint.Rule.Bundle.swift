public import Lint
internal import Linter_Rule_Rules
internal import Rule_Linter_Rule_Naming
internal import Rule_Linter_Rule_Product

extension Lint.Rule.Bundle {
    /// The rules of a product (an app, a server, a command line, a web client, an instance, a host repository), as the
    /// architecture of coenttb, census and rule.codes products states them: the rule bundle and the product
    /// rules. `rule codes lint` lints a repository that states `class: product` with it.
    ///
    /// A product is not a library package, so the rule bundle's library rules do not judge it (rule-codes/rule#67).
    public static let product: [Lint.Rule.Configuration] =
        Lint.Rule.Bundle.rule.filter { !library.contains($0.rule.id.underlying) }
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

    /// The rules of the rule bundle that state what a library package is, by id: I4 (a primary target that claims
    /// the package's concept, and products named after it), I6 (only library targets and their tests) and I7 (a
    /// target outside the primary target's closure sits behind a trait, and each consumer names the traits it uses).
    static let library: Swift.Set<Swift.String> = [
        "no primary target",
        "product name",
        "target kind",
        "untraited partial dependency",
        "unnamed product trait",
    ]
}
