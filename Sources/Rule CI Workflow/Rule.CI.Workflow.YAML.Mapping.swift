import GitHub
public import Rule

extension Rule.CI.Workflow.YAML {
    public struct Mapping: Sendable, Equatable {

        public let entries: [Entry]

        public init(_ entries: [Entry]) {
            self.entries = entries
        }
    }
}

extension Rule.CI.Workflow.YAML.Mapping {
    public typealias Entry = (key: Rule.CI.Workflow.YAML.Node, value: Rule.CI.Workflow.YAML.Node)

    public static func == (lhs: Self, rhs: Self) -> Bool {
        guard lhs.entries.count == rhs.entries.count else { return false }
        for (left, right) in zip(lhs.entries, rhs.entries) {
            guard left.key == right.key, left.value == right.value else { return false }
        }
        return true
    }

    public subscript(node key: Rule.CI.Workflow.YAML.Node) -> Rule.CI.Workflow.YAML.Node? {
        entries.first { $0.key == key }?.value
    }

    public subscript(key: String) -> Rule.CI.Workflow.YAML.Node? {
        self[node: .text(key)]
    }

    public var textKeys: [String] {
        entries.compactMap(\.key.text)
    }
}
