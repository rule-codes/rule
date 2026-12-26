#if Command
    internal import Rule
    internal import SwiftParser
    internal import SwiftSyntax

    extension Rule.Break {
        package struct Uses: Sendable, Hashable {
            var aside: Swift.Set<Swift.String> = []
            var others: Swift.Set<Swift.String> = []
            var hashers: Swift.Set<Swift.String> = []
            var shared: Swift.Set<Swift.String> = []
            var callers: [Swift.String: Swift.Set<Caller>] = [:]
            var edge = Rule.Break.Edge()
        }
    }

    extension Rule.Break.Uses {
        package init(_ texts: some Swift.Sequence<Swift.String>) {
            self.init()
            for text in texts {
                let own = Self(in: Syntax(Parser.parse(source: text)))
                aside.formUnion(own.aside)
                others.formUnion(own.others)
                hashers.formUnion(own.hashers)
                shared.formUnion(own.shared)
                callers.merge(own.callers) { $0.union($1) }
                edge.merge(own.edge)
            }
        }

        init(in node: Syntax) {
            let visitor = Visitor(asides: Names.asides(in: node))
            visitor.walk(node)
            self = visitor.uses
        }

        func isHashing(_ name: Swift.String) -> Swift.Bool {
            var waiting = [name]
            var seen: Swift.Set<Swift.String> = []
            var isHashed = false
            while let next = waiting.popLast() {
                guard seen.insert(next).inserted else { continue }
                guard hashers.contains(next), !shared.contains(next) else { return false }
                for caller in callers[next] ?? [] {
                    switch caller {
                    case .hash: isHashed = true
                    case .function(let name): waiting.append(name)
                    case .other: return false
                    }
                }
            }
            return isHashed
        }

        func isAside(_ name: Swift.String) -> Swift.Bool { aside.contains(name) && !others.contains(name) }
    }
#endif
