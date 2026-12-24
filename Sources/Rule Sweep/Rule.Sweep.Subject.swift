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
                let nodes = graph.mapValues { node in
                    Sweep::Sweep.Node(content: node.content, dependencies: node.dependencies, nested: node.nested, outside: node.outside)
                }
                guard let subject = Sweep::Sweep.Subject(name, in: nodes) else { return nil }
                self.content = subject.content
                self.beneath = subject.beneath
                self.outside = subject.outside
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
