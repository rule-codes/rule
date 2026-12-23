#if Command
    internal import Package_Manager_Model
    internal import Rule

    extension Rule.Composition.Workspace {
        struct Demand: Swift.Sendable, Swift.Hashable {
            let member: Swift.String
            let package: Swift.String
            let trait: Swift.String
            let condition: Swift.Set<Swift.String>
        }
    }

    extension Rule.Composition.Workspace.Demand {
        static func met(by members: [Rule.Composition.Member]) -> [Swift.String: Swift.Set<Swift.String>] {
            var enabling: [Swift.String: [Swift.String: [Swift.String]]] = [:]
            var demands: [Self] = []
            for member in members {
                let name = "\(member.name)"
                enabling[name] = Dictionary(member.manifest.traits.map { ($0.name, $0.enabledTraits) }) { $1 }
                for dependency in member.manifest.dependencies {
                    demands += dependency.traits.map { trait in
                        .init(member: name, package: "\(dependency.identity)".lowercased(), trait: trait.name, condition: trait.condition?.traits ?? [])
                    }
                }
            }
            var on: [Swift.String: Swift.Set<Swift.String>] = [:]
            func turn(_ package: Swift.String, _ trait: Swift.String) -> Swift.Bool {
                guard on[package, default: []].insert(trait).inserted else { return false }
                for enabled in enabling[package]?[trait] ?? [] { _ = turn(package, enabled) }
                return true
            }
            for package in enabling.keys { _ = turn(package, "default") }
            var isChanged = true
            while isChanged {
                isChanged = false
                for demand in demands where demand.condition.isEmpty || !demand.condition.isDisjoint(with: on[demand.member] ?? []) {
                    isChanged = turn(demand.package, demand.trait) || isChanged
                }
            }
            return on
        }
    }
#endif
