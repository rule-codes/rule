#if Command
    import Rule

    extension Rule.Application.Tag {
        struct Closure: Swift.Sendable, Swift.Equatable {
            var roles: [Swift.String: Pin.Role]
            var takes: [Swift.String: Swift.Set<Swift.String>]
        }
    }

    extension Rule.Application.Tag.Closure {
        init(snapshot: [Rule.Application.Tag.Pin], takes: [Swift.String: Swift.Set<Swift.String>]) {
            self.init(
                roles: Swift.Dictionary(snapshot.map { ($0.name, $0.role) }, uniquingKeysWith: { first, _ in first }),
                takes: takes
            )
        }

        var rows: [Swift.String] { roles.filter { $0.value == .row }.keys.sorted() }

        func reach(of name: Swift.String) -> Swift.Set<Swift.String> {
            var reached: Swift.Set<Swift.String> = []
            var queue = [name]
            while let next = queue.popLast() {
                for taken in takes[next] ?? [] where taken != name && !reached.contains(taken) {
                    reached.insert(taken)
                    if roles[taken] != .released { queue.append(taken) }
                }
            }
            return reached
        }

        func settled(among candidates: Swift.Set<Swift.String>) -> Swift.Set<Swift.String> {
            var settled: Swift.Set<Swift.String> = []
            var grew = true
            while grew {
                grew = false
                for name in rows where candidates.contains(name) && !settled.contains(name) {
                    let held = (takes[name] ?? []).allSatisfy { $0 == name || roles[$0] == .released || settled.contains($0) }
                    guard held else { continue }
                    settled.insert(name)
                    grew = true
                }
            }
            return settled
        }

        var closed: Swift.Set<Swift.String> { settled(among: Swift.Set(rows)) }

        func open(of name: Swift.String) -> [Swift.String] {
            let closed = closed
            return reach(of: name).filter { roles[$0] != .released && !closed.contains($0) }.sorted()
        }
    }
#endif
