public import Lint
internal import Linter_Rule_Rules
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
            let rule: Lint.Rule
            if Lint.Rule.Bundle.spelling.contains(configuration.rule.id) {
                rule = configuration.rule.`sparing C mirrors`
            } else if Lint.Rule.Bundle.boundary.contains(configuration.rule.id) {
                rule = configuration.rule.`sparing C arguments`
            } else {
                return configuration
            }
            return Lint.Rule.Configuration(rule: rule, mode: configuration.mode, severity: configuration.severity)
        }

    /// The naming rules that judge how a declaration's own name is spelled. In a standards package a declaration
    /// that mirrors a foreign C interface keeps that interface's spelling (Coen, 4 December 2026, on
    /// rule-codes/Issues#102), so these rules give no finding on it there; every other rule still does.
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

    /// The rules that judge how a value is unwrapped or typed at a call. In a standards package a raw value or a
    /// parameter handed straight to a C function is the C interface's own integer or pointer (Coen, 4 December 2026,
    /// on rule-codes/rule#39), so these rules give no finding on it there (`Naming.Boundary`); every other rule
    /// still does, and these rules still judge every other site.
    public static let boundary: Swift::Set<Lint.Rule.ID> = [
        Lint.Rule.`raw value access`.id,
        Lint.Rule.`chained rawvalue access`.id,
        Lint.Rule.`int public parameter`.id,
    ]
}
