#if Command
    internal import Rule

    extension Rule.Trap.Reading {
        func values(
            _ usr: Swift.String,
            _ arguments: [Rule.Trap.Node],
            _ receiver: Rule.Trap.Node?,
            _ facts: Rule.Trap.Facts
        ) -> Rule.Trap.Handed? {
            guard let names = index.declarations[usr]?.parameters, names.count == arguments.count else { return nil }
            var handed = Rule.Trap.Handed(entry: entry(names, arguments, receiver, facts))
            handed.left = .init(zip(names, arguments).filter { $0.1.kind == "default_argument_expr" }.map(\.0))
            var apart: Swift.Set<Swift.String> = []
            for (type, argument) in zip(index.taken[usr] ?? [], arguments) where Self.generic(type) {
                let name = Rule.Trap.Handed.unmarked(type)
                let given = Rule.Trap.Handed.unmarked(argument.type)
                if given.isEmpty || handed.types[name].map({ $0 != given }) ?? false { apart.insert(name) }
                handed.types[name] = given
            }
            for name in apart { handed.types[name] = nil }
            handed.receiver = receiver.flatMap { $0.kind == "type_expr" ? nil : Rule.Trap.Handed.unmarked($0.type) }
            return handed
        }

        mutating func take(_ handed: Rule.Trap.Handed, defaults: [Rule.Trap.Node], _ facts: inout Rule.Trap.Facts) {
            var ranges = handed.entry.ranges
            for parameter in defaults where handed.left.contains(parameter.name) {
                facts.open[parameter.name] = nil
                guard let standing = parameter["expression"] else { continue }
                var apart = self
                var none = Rule.Trap.Facts()
                ranges[parameter.name] = apart.values(standing, &none)
            }
            for (name, range) in ranges {
                facts.take(.from(name, range.low))
                facts.take(.upTo(name, range.high))
                guard range.low == range.high, !changing.contains(name) else { continue }
                facts.open[name] = nil
                facts.reaches[name] = .init(low: range.low, high: range.high, roots: [])
            }
            for relation in handed.entry.relations { facts.take(relation) }
        }

        func freed(_ node: Rule.Trap.Node, _ facts: Rule.Trap.Facts) -> Swift.Set<Swift.String>? {
            guard let (summary, _) = summary(of: node, facts), let free = summary.free else { return nil }
            var roots: Swift.Set<Swift.String> = []
            for root in free {
                let first = Swift.String(root.prefix { $0 != "." })
                guard let given = argument(of: Self.bare(node), named: first, summary), let open = open(given, facts), open.count == 1, let one = open.first,
                    roots.insert("\(one)\(root.dropFirst(first.count))").inserted
                else { return nil }
            }
            return roots
        }
    }
#endif
