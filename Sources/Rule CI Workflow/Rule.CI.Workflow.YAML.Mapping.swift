#if Command
    package import Rule

    extension Rule.CI.Workflow.YAML {
        package struct Mapping: Sendable, Equatable {

            package let entries: [Entry]

            package init(_ entries: [Entry]) {
                self.entries = entries
            }
        }
    }

    extension Rule.CI.Workflow.YAML.Mapping {
        package typealias Entry = (key: Rule.CI.Workflow.YAML.Node, value: Rule.CI.Workflow.YAML.Node)

        package static func == (lhs: Self, rhs: Self) -> Bool {
            guard lhs.entries.count == rhs.entries.count else { return false }
            for (left, right) in zip(lhs.entries, rhs.entries) {
                guard left.key == right.key, left.value == right.value else { return false }
            }
            return true
        }

        package subscript(node key: Rule.CI.Workflow.YAML.Node) -> Rule.CI.Workflow.YAML.Node? {
            entries.first { $0.key == key }?.value
        }

        package subscript(key: String) -> Rule.CI.Workflow.YAML.Node? {
            self[node: .text(key)]
        }

        package var textKeys: [String] {
            entries.compactMap(\.key.text)
        }
    }
#endif
