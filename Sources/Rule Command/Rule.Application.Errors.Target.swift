#if Command
    import JSON
    import Package_Manager_Model
    import Rule
    import Rule_Composition

    extension Rule.Application.Errors {
        struct Target: Hashable {
            let name: Swift.String
            let below: [Swift.String]
            var folder: Swift.String? = nil
        }
    }

    extension Rule.Application.Errors.Target {
        static func ordered(_ dump: JSON) -> [Self] {
            let listed = (dump["targets"].array ?? []).filter { !["plugin", "system", "binary"].contains(Swift.String($0["type"])) }
            let names = Swift.Set(listed.map { Swift.String($0["name"]) })
            return ordered(
                listed.map { target in
                    let edges = (target["dependencies"].array ?? []).compactMap { ($0["byName"].array ?? $0["target"].array)?.first.map { Swift.String($0) } }
                    let name = Swift.String(target["name"])
                    let parent = Swift.String(target["type"]) == "test" ? "Tests" : "Sources"
                    let stated = Swift.String(target["path"])
                    return Self(name: name, below: edges.filter(names.contains), folder: stated.isEmpty ? "\(parent)/\(name)" : stated)
                }
            )
        }

        static func ordered(_ composition: Rule::Rule.Composition, judging judged: Swift.Set<Swift.String>) -> [Self] {
            var provided: [Package.Manifest.Target.Dependency: [Swift.String]] = [:]
            for member in composition.members {
                for product in member.manifest.products {
                    provided[.product(name: product.name, package: member.name)] = product.targets.map { "\($0)" }
                }
            }
            var owned: Swift.Set<Swift.String> = []
            let targets = composition.members.flatMap { member in
                let renamed = Swift.Set(composition.renamed(in: member))
                let kept = member.manifest.targets.filter { ![.plugin, .system, .binary].contains($0.kind) }
                let own = Swift.Set(kept.map(\.name))
                return kept.map { target in
                    let name = renamed.contains(target.name) ? "\(member.name) \(target.name)" : "\(target.name)"
                    if judged.contains("\(member.name)") { owned.insert(name) }
                    let below = target.dependencies.flatMap { dependency -> [Swift.String] in
                        switch dependency {
                        case .target(let name): own.contains(name) ? ["\(name)"] : []
                        case .byName(let name): own.contains(.init(_unchecked: name)) ? [name] : []
                        case .product: provided[dependency] ?? []
                        }
                    }
                    return Self(name: name, below: below)
                }
            }
            return ordered(targets).filter { owned.contains($0.name) }
        }

        private static func ordered(_ targets: [Self]) -> [Self] {
            var left = targets
            var ordered: [Self] = []
            var placed: Swift.Set<Swift.String> = []
            while !left.isEmpty {
                let ready = left.filter { $0.below.allSatisfy(placed.contains) }
                guard !ready.isEmpty else { return ordered + left }
                ordered += ready
                placed.formUnion(ready.map(\.name))
                left.removeAll { placed.contains($0.name) }
            }
            return ordered
        }
    }
#endif
