public import Lint
internal import Linter_Rule_Rules
internal import Rule_Linter_Rule_Manifest
internal import Rule_Linter_Rule_Naming
internal import Rule_Linter_Rule_Raw_Value
internal import Rule_Linter_Rule_Structure

extension Lint.Rule.Bundle {
    public static let standards: [Lint.Rule.Configuration] =
        Lint.Rule.Bundle.rule.excluding(rules: [
            Lint.Rule.`compound identifier`.id,
            Lint.Rule.`compound type name`.id,
            Lint.Rule.`file name nested path`.id,
            Lint.Rule.`extension file naming`.id,
        ]).map { configuration in
            if configuration.rule.id == Lint.Rule.`path name grammar`.id {
                return .enable(.`path name grammar of directories`, severity: configuration.severity)
            }
            if configuration.rule.id == Lint.Rule.`repository name`.id {
                return .enable(.`repository name of a standards package`, severity: configuration.severity)
            }
            let rule: Lint.Rule
            if Lint.Rule.Bundle.spelling.contains(configuration.rule.id) {
                rule = configuration.rule.`sparing C mirrors`
            } else if Lint.Rule.Bundle.boundary.contains(configuration.rule.id) {
                rule = configuration.rule.`sparing C arguments`
            } else {
                return configuration
            }
            return Lint.Rule.Configuration(rule: rule, mode: configuration.mode, severity: configuration.severity)
        } + [.enable(.`standard name`)]

    public static let spelling: Swift::Set<Lint.Rule.ID> = [
        Lint.Rule.`ad hoc box class`.id,
        Lint.Rule.`ascii identifier`.id,
        Lint.Rule.`associated type shadows namespace`.id,
        Lint.Rule.`hoisted name underscore`.id,
        Lint.Rule.`namespace adoption typealias`.id,
        Lint.Rule.`nested tag`.id,
        Lint.Rule.`property named flags`.id,
        Lint.Rule.`redundant prefix`.id,
        Lint.Rule.`single type namespace`.id,
        Lint.Rule.`tag suffix`.id,
        Lint.Rule.`type name capital`.id,
        Lint.Rule.`unification typealias`.id,
        Lint.Rule.`variable named impl`.id,
    ]

    public static let boundary: Swift::Set<Lint.Rule.ID> = [
        Lint.Rule.`raw value access`.id,
        Lint.Rule.`chained rawvalue access`.id,
        Lint.Rule.`int public parameter`.id,
    ]
}
