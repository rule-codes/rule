#if Command
    package import JSON
    internal import Rule

    extension Rule.Sweep.Choice {
        package struct Tested: Swift.Sendable, Swift.Equatable {
            package let names: [Swift.String]?

            package init(
                heads: [Swift.String: Swift.String],
                names: [Swift.String],
                dependencies: [Swift.String: [Swift.String]],
                state: JSON,
                owed: Swift.Set<Swift.String> = []
            ) {
                var kept: [Swift.String: Swift.String] = [:]
                for (name, sha) in state["heads"].object ?? [] { kept[name] = Swift.String(sha) }
                guard !kept.isEmpty else {
                    self.names = nil
                    return
                }
                var users: [Swift.String: [Swift.String]] = [:]
                for (name, below) in dependencies {
                    for each in below where each != name { users[each, default: []].append(name) }
                }
                var reached: Swift.Set<Swift.String> = []
                var next = names.filter { kept[$0] != heads[$0] }
                while let each = next.popLast() {
                    guard reached.insert(each).inserted else { continue }
                    next += users[each] ?? []
                }
                self.names = names.filter { reached.contains($0) || owed.contains($0) }
            }
        }
    }
#endif
