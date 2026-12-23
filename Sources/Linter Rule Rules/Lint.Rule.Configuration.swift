#if Command
    internal import Lint
    internal import Lint_Place
    internal import Rule_Linter_Rule_Manifest
    internal import Rule_Linter_Rule_Naming

    extension Lint.Rule.Configuration {
        internal var ofStandard: Self {
            let id = rule.id
            let replaced: Lint.Rule
            if Lint.Rule.Bundle.compound.contains(id) {
                replaced = rule.inapplicable(where: "in a standards package")
            } else if id == Lint.Rule.`path name grammar`.id {
                replaced = .`path name grammar of directories`
            } else if id == Lint.Rule.`repository name`.id {
                replaced = .`repository name of a standards package`
            } else if id == Lint.Rule.`fleet word`.id {
                replaced = .`fleet word of a standards package`
            } else if Lint.Rule.Bundle.spelling.contains(id) {
                replaced = rule.`sparing C mirrors`
            } else if Lint.Rule.Bundle.boundary.contains(id) {
                replaced = rule.`sparing C arguments`
            } else {
                return self
            }
            return Self(rule: replaced, mode: mode, severity: severity)
        }

        internal var inFork: Self {
            guard Lint.Rule.Bundle.surface.contains(rule.id) else { return self }
            return Self(rule: rule.inapplicable(where: "in a fork"), mode: mode, severity: severity)
        }

        internal var outsideStandards: Self {
            guard rule.id == Lint.Rule.`standard name`.id else { return self }
            return Self(rule: rule.inapplicable(where: "outside standards packages"), mode: mode, severity: severity)
        }
    }
#endif
