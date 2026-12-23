#if Command
    internal import Package_Manager
    package import Package_Manager_Model
    internal import Product_Macro
    package import Rule

    extension Rule.Composition {
        @Memberwise
        package struct Loop: Swift.Sendable, Swift.Equatable {
            package var members: [Package.Name]
            package var cycle: [Package.Name]
        }
    }

    extension Rule.Composition.Loop {
        package var line: Swift.String {
            "\(members.count) packages: " + cycle.map { "\($0)" }.joined(separator: " → ")
        }
    }

    extension Rule.Composition {
        package static func loops(among members: [Rule.Composition.Member]) -> [Loop] {
            let graph = Graph(members)
            return graph.components().filter { $0.count > 1 }.map { component in
                let names = component.sorted()
                return Loop(
                    members: names.map { Package.Name(_unchecked: $0) },
                    cycle: graph.cycle(through: names[0], within: Swift.Set(names)).map { Package.Name(_unchecked: $0) }
                )
            }
            .sorted { "\($0.members[0])" < "\($1.members[0])" }
        }
    }
#endif
