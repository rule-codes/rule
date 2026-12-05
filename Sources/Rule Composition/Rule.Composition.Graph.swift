public import Rule_Model

extension Rule.Composition {
    /// The members by name, each with the names of the members it depends on, in the order of the names.
    struct Graph {
        var edges: [Swift.String: [Swift.String]]

        init(_ members: [Member]) {
            let names = Swift.Set(members.map { "\($0.name)" })
            var edges: [Swift.String: [Swift.String]] = [:]
            for member in members {
                edges["\(member.name)"] = member.dependencies.intersection(names).sorted()
            }
            self.edges = edges
        }

        /// The strongly connected components, by Tarjan's algorithm.
        func components() -> [[Swift.String]] {
            var index: [Swift.String: Swift.Int] = [:]
            var low: [Swift.String: Swift.Int] = [:]
            var stack: [Swift.String] = []
            var onStack: Swift.Set<Swift.String> = []
            var found: [[Swift.String]] = []
            func visit(_ name: Swift.String) {
                index[name] = index.count
                low[name] = index[name]
                stack.append(name)
                onStack.insert(name)
                for next in edges[name] ?? [] {
                    if index[next] == nil {
                        visit(next)
                        low[name] = Swift.min(low[name] ?? 0, low[next] ?? 0)
                    } else if onStack.contains(next) {
                        low[name] = Swift.min(low[name] ?? 0, index[next] ?? 0)
                    }
                }
                guard low[name] == index[name] else { return }
                var component: [Swift.String] = []
                while let top = stack.popLast() {
                    onStack.remove(top)
                    component.append(top)
                    if top == name { break }
                }
                found.append(component)
            }
            for name in edges.keys.sorted() where index[name] == nil {
                visit(name)
            }
            return found
        }

        /// A shortest way from `start` back to `start` through `within`, found breadth first.
        func cycle(through start: Swift.String, within: Swift.Set<Swift.String>) -> [Swift.String] {
            var previous: [Swift.String: Swift.String] = [:]
            var queue = [start]
            var head = 0
            while head < queue.count {
                let name = queue[head]
                head += 1
                for next in edges[name] ?? [] where within.contains(next) {
                    if next == start {
                        var path = [start]
                        var step: Swift.String? = name
                        while let current = step, current != start {
                            path.append(current)
                            step = previous[current]
                        }
                        return [start] + path.dropFirst().reversed() + [start]
                    }
                    guard previous[next] == nil, next != start else { continue }
                    previous[next] = name
                    queue.append(next)
                }
            }
            return [start]
        }
    }
}
