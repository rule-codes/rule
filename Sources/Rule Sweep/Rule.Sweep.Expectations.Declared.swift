#if Command
    import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Sweep.Expectations {
        struct Declared: Sendable {
            var bodies: [Swift.String: Swift.Set<[Word]>] = [:]
            var shapes: [Swift.String: Swift.Set<[Word]>] = [:]
            var signatures: Swift.Set<Signature> = []
        }
    }

    extension Rule.Sweep.Expectations.Declared {
        init(_ text: Swift.String) {
            let reader = Rule.Sweep.Expectations.Declarations(viewMode: .sourceAccurate)
            reader.walk(Parser.parse(source: text))
            self = reader.found
        }

        mutating func merge(_ other: Self) {
            bodies.merge(other.bodies) { $0.union($1) }
            shapes.merge(other.shapes) { $0.union($1) }
            signatures.formUnion(other.signatures)
        }

        func names(renamedIn later: Self) -> Swift.Set<Swift.String> {
            let gone = bodies.keys.filter { later.bodies[$0] == nil }
            let bodies = later.hidden(later.bodies.keys.filter { self.bodies[$0] == nil })
            return Swift.Set(gone.filter { !hidden([$0]).isDisjoint(with: bodies) })
        }

        private func hidden(_ names: [Swift.String]) -> Swift.Set<[Rule.Sweep.Expectations.Word]> {
            var found: Swift.Set<[Rule.Sweep.Expectations.Word]> = []
            for name in names {
                for body in (shapes[name] ?? []).union(bodies[name] ?? []) where body.count > 2 { found.insert(body.map { $0.hiding([name]) }) }
            }
            return found
        }
    }
#endif
