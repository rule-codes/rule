#if Command
    import Package_Manager_Model
    import Rule
    import Rule_Composition
    import Rule_Sweep

    extension Rule.Application.Compose {
        struct Reading {
            var members: [Rule::Rule.Composition.Member]
            var unreadable: [Unreadable]
        }
    }

    extension Rule.Application.Compose.Reading {
        static let unreadable = Rule::Rule.Sweep.Outage.unreadable

        static func leaving(_ missing: Swift.Set<Swift.String>, among members: [Rule::Rule.Composition.Member]) -> [Unreadable] {
            let names = Swift.Set(missing.map { Package.Name(_unchecked: $0) })
            let indirect = Swift.Set(Rule::Rule.Composition.dependents(of: names, among: members))
            return members.compactMap { member in
                if !member.dependencies.isDisjoint(with: missing) {
                    return .init(member: member, detail: "it takes \(unreadable)")
                }
                guard indirect.contains(member.name) else { return nil }
                return .init(member: member, detail: "it depends on a package that needs \(unreadable)")
            }
        }
    }
#endif
