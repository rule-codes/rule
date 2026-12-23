#if Command
    package import Rule
    package import Rule_Composition
    package import Sweep

    extension Rule.Sweep {
        package struct Subject: Swift.Sendable, Swift.Equatable {
            package let content: Swift.String
            package let beneath: [Swift.String: Swift.String]
            package let outside: [Swift.String]

            package init?(_ name: Swift.String, in graph: [Swift.String: Rule.Composition.Plan.Node]) {
                guard let node = graph[name] else { return nil }
                var beneath: [Swift.String: Swift.String] = [:]
                var outside = Swift.Set(node.outside)
                var next = node.dependencies + node.nested
                while let each = next.popLast() {
                    guard each != name, beneath[each] == nil, let reached = graph[each] else { continue }
                    beneath[each] = reached.content
                    outside.formUnion(reached.outside)
                    next += reached.dependencies
                }
                self.content = node.content
                self.beneath = beneath
                self.outside = outside.sorted()
            }
        }
    }

    extension Rule.Sweep.Subject {
        package func measurement(
            resolved: [Swift.String: Swift.String],
            compiler: Swift.String,
            machine: Swift.String,
            check: Swift.String
        ) -> Sweep::Sweep.Measurement {
            .init(content: content, beneath: beneath, outside: resolved, compiler: compiler, machine: machine, check: check)
        }
    }
#endif
