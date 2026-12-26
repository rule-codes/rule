#if Command
    package import Rule

    extension Rule.Composition.Plan {
        package struct Division: Swift.Sendable {
            package let nodes: [Swift.String: Node]

            package init(nodes: [Swift.String: Node]) {
                self.nodes = nodes
            }
        }
    }

    extension Rule.Composition.Plan.Division {
        package func part(_ id: Swift.String, testing tested: [Swift.String]) -> Rule.Composition.Plan.Part {
            let members = tested.reduce(into: Swift.Set<Swift.String>()) { $0.formUnion(closure(of: $1)) }
            return .init(id: id, tested: tested, members: members.sorted(), files: weight(of: members))
        }

        package func halves(of part: Rule.Composition.Plan.Part, without done: Swift.Set<Swift.String>) -> [Rule.Composition.Plan.Part] {
            let left = part.tested.filter { !done.contains($0) }
            guard left.count > 1 else { return [] }
            var rest = left.map { (name: $0, closure: closure(of: $0)) }
            var chosen: Swift.Set<Swift.String> = []
            var members: Swift.Set<Swift.String> = []
            while chosen.count < left.count / 2 {
                let costs = rest.map { weight(of: $0.closure.subtracting(members)) }
                let heaviest = costs.indices.max { costs[$0] < costs[$1] }
                let nearest = costs.indices.min { costs[$0] < costs[$1] }
                guard let next = chosen.isEmpty ? heaviest : nearest else { break }
                let taken = rest.remove(at: next)
                chosen.insert(taken.name)
                members.formUnion(taken.closure)
            }
            return [left.filter(chosen.contains), left.filter { !chosen.contains($0) }].map { self.part(part.id, testing: $0) }
        }

        func closure(of name: Swift.String) -> Swift.Set<Swift.String> {
            var seen: Swift.Set<Swift.String> = [name]
            var queue = [name]
            while let next = queue.popLast() {
                for dependency in nodes[next]?.dependencies ?? [] where nodes[dependency] != nil && seen.insert(dependency).inserted {
                    queue.append(dependency)
                }
            }
            return seen
        }

        func weight(of names: Swift.Set<Swift.String>) -> Swift.Int {
            names.reduce(0) { $0 + (nodes[$1]?.files ?? 0) + 5 }
        }

        func outside(_ names: Swift.Set<Swift.String>) -> Swift.Set<Swift.String> {
            names.reduce(into: Swift.Set<Swift.String>()) { $0.formUnion(nodes[$1]?.outside ?? []) }.subtracting(["swiftlang/swift-syntax"])
        }

        func twins(of names: Swift.Set<Swift.String>) -> Swift.Set<Swift.String> {
            outside(names).reduce(into: []) { found, address in
                let parts = address.lowercased().split(separator: "/").map(Swift.String.init)
                guard let owner = parts.first, let name = parts.last, parts.count == 2 else { return }
                found.formUnion([name, "\(owner)-\(name)"])
                if owner == Rule.forks, name.hasPrefix("apple-") { found.insert(Swift.String(name.dropFirst("apple-".count))) }
            }
        }

        func clash(_ one: Swift.Set<Swift.String>, _ other: Swift.Set<Swift.String>) -> Swift.Bool {
            !twins(of: one).isDisjoint(with: other.map { $0.lowercased() }) || !twins(of: other).isDisjoint(with: one.map { $0.lowercased() })
        }
    }
#endif
