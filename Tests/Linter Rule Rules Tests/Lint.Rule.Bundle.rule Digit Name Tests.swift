#if Command
    import Lint
    import Lint_Place
    import Lint_Rule
    import Linter_Rule_Rules
    import Rule
    import Rule_Linter_Rule_Architecture
    import SwiftParser
    import SwiftSyntax
    import Testing

    extension Lint.Rule.Bundle.Test {
        @Suite
        struct `digit name Tests` {}
    }

    extension Lint.Rule.Bundle.Test.`digit name Tests` {
        static func rules(for name: Swift::String, kind: Rule.Kind) -> [Lint.Rule] {
            Lint.Rule.Bundle.rule.located(
                in: Rule.Repository.Coordinate(name: name, kind: kind),
                standing: Rule.Repository.Standing(kind: kind.name)
            )
            .map(\.rule)
        }

        @Test(arguments: ["3d-systems", "3d-systems-stl", "radix"], [Rule.Kind.composition, .standard])
        func `every control of the bundle holds whatever the repository's name begins with`(name: Swift::String, kind: Rule.Kind) {
            for rule in Self.rules(for: name, kind: kind) {
                for outcome in rule.outcomes() {
                    #expect(outcome.holds, "\(name): \(outcome)")
                }
            }
        }

        @Test(arguments: ["3d-systems", "3d-systems-stl", "radix", "self"])
        func `the examples that write the owner's name are Swift`(name: Swift::String) {
            let owners: Swift::Set<Lint.Rule.ID> = [Lint.Rule.`top level type owner`.id, Lint.Rule.`claimed path owner`.id]
            let rules = Self.rules(for: name, kind: .composition).filter { owners.contains($0.id) }
            #expect(rules.count == 2)
            for control in rules.flatMap(\.controls) {
                #expect(!Parser.parse(source: control.source).hasError, "\(control.id): \(control.source)")
            }
        }
    }
#endif
