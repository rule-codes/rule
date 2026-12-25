#if Command
    internal import Rule

    extension Rule.Trap {
        struct Source {
            let tree: Node
            let parameters: [Node]
            let making: Swift.Bool
            let hidden: Swift.Bool
            let entry: Entry?
            let state: Swift.Set<Relation>
            let own: Swift.String?
        }
    }

    extension Rule.Trap.Source {
        static func own(_ node: Rule.Trap.Node) -> Swift.String? {
            if node.kind == "declref_expr", node.reference?.name == "self", Rule.Trap.Reading.generic(node.type) { return Rule.Trap.Handed.unmarked(node.type) }
            return node.children.lazy.compactMap(own).first
        }
    }
#endif
