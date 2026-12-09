public import Lint
internal import Linter_Rule_Rules
internal import Rule_Linter_Rule_Adapter
internal import Rule_Linter_Rule_Architecture
internal import Rule_Linter_Rule_Feature
internal import Rule_Linter_Rule_Manifest
internal import Rule_Linter_Rule_Naming
internal import Rule_Linter_Rule_Product
internal import Rule_Linter_Rule_SQL
internal import Rule_Linter_Rule_Seam
internal import Rule_Linter_Rule_View

extension Lint.Rule.Bundle {
    /// The rules of a product (an app, a server, a command line, a web client, an instance, a host repository), as the
    /// architecture of coenttb, census and rule.codes products states them: the rule bundle and the product
    /// rules. `rule codes lint` lints a repository that states `class: product` with it.
    ///
    /// A product is not a library package, so the rule bundle's library rules do not judge it (rule-codes/rule#67).
    /// Its adapters are named for the Apple frameworks they adapt, so the naming rules read each framework's name as
    /// one word.
    public static let product: [Lint.Rule.Configuration] =
        (Lint.Rule.Bundle.rule.filter { !library.contains($0.rule.id.underlying) }.map(Self.apple)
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
            .enable(.`markdown file`),
            .enable(.`product root type`),
        ]
        + seams + adapters + sql + features + views).`skipping deprecated`

    /// The seams between a product's core, its store, its presentation and its compositions.
    static let seams: [Lint.Rule.Configuration] = [
        .enable(.`core seam`),
        .enable(.`sql seam`),
        .enable(.`presentation seam`),
        .enable(.`server seam`),
        .enable(.`store connection seam`),
        .enable(.`target role`),
        .enable(.`host boundary`),
        .enable(.`product edge`),
    ]

    /// Where an Apple framework and an API with an owner are used: in the adapter named for it.
    static let adapters: [Lint.Rule.Configuration] = [
        .enable(.`framework import`),
        .enable(.`owned api`),
    ]

    /// How a product writes and runs SQL.
    static let sql: [Lint.Rule.Configuration] = [
        .enable(.`sql label`),
        .enable(.`sql string`),
        .enable(.`sql registry`(exceptions: .none)),
        .enable(.`sql fragment`),
        .enable(.`sql edge`),
        .enable(.`grdb import`),
        .enable(.`fetch call`),
        .enable(.`database closure type`),
    ]

    /// How a feature holds state and animates what it sets.
    static let features: [Lint.Rule.Configuration] = [
        .enable(.`user defaults`),
        .enable(.`feature with animation`),
        .enable(.`observing animation`),
        .enable(.`unlanded modify`),
        .enable(.`derived state`),
        .enable(.`change of computed`),
        .enable(.`state library`),
        .enable(.`device check`),
        .enable(.`method sugar`),
    ]

    /// What a SwiftUI view may hold, animate and put in its toolbar.
    static let views: [Lint.Rule.Configuration] = [
        .enable(.`with animation`),
        .enable(.`animation modifier`),
        .enable(.`unanimated send`),
        .enable(.`unanimated binding`),
        .enable(.`collection reread`),
        .enable(.`toolbar identity`),
        .enable(.`state identity`),
        .enable(.`toolbar hidden`),
        .enable(.`view state`, severity: .error),
        .enable(.`view logic`, severity: .error),
    ]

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

    /// The words a product's names may hold as one word: the Apple frameworks its adapters are named for.
    static let words: Swift.Set<Swift.String> = Lint.Framework.apple.union(["SQLite", "YouTube"])

    /// `configuration` with the naming rules reading `words` as one word each, and Foundation's `NS` names judged
    /// AppKit's or UIKit's in a file that imports one of them.
    static func apple(_ configuration: Lint.Rule.Configuration) -> Lint.Rule.Configuration {
        let rules: [Lint.Rule.ID: Lint.Rule] = [
            Lint.Rule.`compound type name`.id: .`compound type name`(words: words),
            Lint.Rule.`path name grammar`.id: .`path name grammar`(words: words),
            Lint.Rule.`manifest naming grammar`.id: .`manifest naming grammar`(words: words, separators: ["."]),
            Lint.Rule.`architecture foundation type`.id: .`architecture foundation type`(
                interfaces: Lint.Framework.interfaces,
                delegates: true
            ),
        ]
        guard let rule = rules[configuration.rule.id] else { return configuration }
        let spared = Lint.Rule.Bundle.signature.contains(rule.id) ? rule.`sparing witnesses` : rule
        return Lint.Rule.Configuration(rule: spared, mode: configuration.mode, severity: configuration.severity)
    }
}
