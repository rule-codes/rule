#if Command
    public import Lint
    public import Lint_Place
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
        public static let product: [Lint.Rule.Configuration] =
            (Lint.Rule.Bundle.rule.filter { !library.contains($0.rule.id.underlying) }.map(Self.apple)
            + shape + seams + adapters + sql + features + views).`skipping deprecated`

        static let shape: [Lint.Rule.Configuration] = [
            .enable(.`heavy dependency`),
            .enable(.`core import`),
            .enable(.`nested package`),
            .enable(.`client contract`),
            .enable(.`word outside words`),
            .enable(.`layer import`),
            .enable(.`main actor in root`),
            .enable(.`product isolation`),
            .enable(.`notification center`),
            .enable(.`markup as text`),
            .enable(.`address as text`),
            .enable(.`route as text`),
            .enable(.`markdown file`),
            .enable(.`product root type`),
            .enable(.`package readme`),
            .enable(.`package name affix`),
            .enable(.`executable declaration`),
            .enable(.`stored task`),
            .enable(.`concurrent requirement`),
            .enable(.`capital type name`),
            .enable(.`ui test target`),
            .enable(.`contract shadow`),
            .enable(.`contract by hand`),
            .enable(.`words value file`),
            .enable(.`contract route`),
            .enable(.`shell store`),
            .enable(.`string catalog`),
            .enable(.`preconcurrency import`),
            .enable(.`xcode package reference`),
            .enable(.`live adapter in tests`),
            .enable(.`area direction`),
        ]

        static let seams: [Lint.Rule.Configuration] = [
            .enable(.`core seam`),
            .enable(.`sql seam`),
            .enable(.`presentation seam`),
            .enable(.`server seam`),
            .enable(.`store connection seam`),
            .enable(.`target role`),
            .enable(.`host boundary`),
            .enable(.`product edge`),
            .enable(.`leaf root`),
            .enable(.`instance dependency`),
            .enable(.`host repository`),
            .enable(.`intents store`),
        ]

        static let adapters: [Lint.Rule.Configuration] = [
            .enable(.`framework import`),
            .enable(.`owned api`),
        ]

        static let sql: [Lint.Rule.Configuration] = [
            .enable(.`sql label`),
            .enable(.`sql string`),
            .enable(.`sql registry`(exceptions: .none)),
            .enable(.`sql fragment`),
            .enable(.`sql edge`),
            .enable(.`store by hand`),
            .enable(.`grdb import`),
            .enable(.`fetch call`),
            .enable(.`unbounded fetch`),
            .enable(.`reduced fetch`, severity: .error),
            .enable(.`shaped returning`),
            .enable(.`query in loop`),
            .enable(.`fetched keys`),
            .enable(.`static condition`),
            .enable(.`offset page`),
            .enable(.`database closure type`),
            .enable(.`schema migration`),
            .enable(.`statement import`),
            .enable(.`test support sql`),
            .enable(.`write result`),
        ]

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
            .enable(.`feature suite isolation`),
        ]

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
            .enable(.`toolbar condition`),
            .enable(.`toolbar item style`),
            .enable(.`toolbar symbol`),
            .enable(.`animation curve`),
            .enable(.`view border`),
            .enable(.`row identity`),
        ]

        static let library: Swift.Set<Swift.String> = [
            "no primary target",
            "product name",
            "target kind",
            "dependencies import",
            "nested library package",
            "clone-less box",
            "carrier column bound",
            "standard name",
        ]

        static let words: Swift.Set<Swift.String> = Lint.Framework.apple.union(["SQLite", "YouTube"])

        static func apple(_ configuration: Lint.Rule.Configuration) -> Lint.Rule.Configuration {
            let rules: [Lint.Rule.ID: Lint.Rule] = [
                Lint.Rule.`ambient input`.id: .`ambient input`,
                Lint.Rule.`compound type name`.id: .`compound type name`(words: words),
                Lint.Rule.`path name grammar`.id: .`path name grammar`(words: words),
                Lint.Rule.`manifest naming grammar`.id: .`manifest naming grammar`(words: words, separators: ["."]),
                Lint.Rule.`architecture foundation type`.id: .`architecture foundation type`(
                    frameworks: Lint.Framework.interfaces
                ),
            ]
            guard let rule = rules[configuration.rule.id] else { return configuration }
            let spared = Lint.Rule.Bundle.signature.contains(rule.id) ? rule.`sparing witnesses` : rule
            return Lint.Rule.Configuration(rule: spared, mode: configuration.mode, severity: configuration.severity)
        }
    }
#endif
