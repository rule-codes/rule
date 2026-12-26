#if Command
    internal import Rule

    extension Rule.Trap.Listing {
        struct Judge {
            let gathering: Gathering
            let traps: [Swift.Bool]
            let shown: [[Swift.Set<Swift.String>]]
            private var known: [Call: Rule.Trap.Verdict] = [:]
            private var under: Swift.Set<Call> = []
            private var left = 20_000

            init(_ gathering: Gathering, traps: [Swift.Bool], shown: [[Swift.Set<Swift.String>]]) {
                self.gathering = gathering
                self.traps = traps
                self.shown = shown
            }
        }
    }

    extension Rule.Trap.Listing.Judge {
        fileprivate struct Call: Hashable {
            let body: Swift.Int
            let values: Rule.Trap.Handed
        }

        private static var depth: Swift.Int { 48 }

        mutating func verdict(on call: Rule.Trap.Found) -> Rule.Trap.Verdict? {
            guard !call.vague, call.callees.count == 1, let values = call.values, let usr = call.callees.first else { return nil }
            let called = (gathering.owners[usr] ?? []).filter { gathering.bodies[$0].symbols.contains(usr) }
            guard !called.isEmpty else { return nil }
            var whole = Rule.Trap.Verdict(safe: true)
            for number in called {
                let one = verdict(number, values)
                whole.safe = whole.safe && one.safe
                whole.ways += one.ways.compactMap { gathering.mapped($0, call, gathering.bodies[number].parameters) }
                whole.take(one.causes)
            }
            if call.shown == nil { whole.ways = [] }
            return whole
        }

        private func unread(_ number: Swift.Int) -> Rule.Trap.Verdict {
            .init(safe: false, ways: shown[number], causes: gathering.causes([number], traps))
        }

        private mutating func verdict(_ number: Swift.Int, _ values: Rule.Trap.Handed) -> Rule.Trap.Verdict {
            guard traps[number] else { return .init(safe: true) }
            let body = gathering.bodies[number]
            guard let source = body.source else { return unread(number) }
            var values = values
            if let own = source.own, let receiver = values.receiver { values.types[own] = receiver }
            values.receiver = nil
            let asked = Call(body: number, values: values)
            if let known = known[asked] { return known }
            guard left > 0, under.count < Self.depth, under.insert(asked).inserted else { return unread(number) }
            left -= 1
            defer { under.remove(asked) }
            let reading = Rule.Trap.Reading.again(body, source, values, gathering.index)
            let cleared = gathering.cleared[number] ?? []
            let found = reading.found.filter { !cleared.contains($0.spot) }
            var verdict = Rule.Trap.Verdict(safe: found.isEmpty, ways: found.filter { $0.kind != .unseen }.compactMap(\.shown))
            verdict.take(found.filter(\.traps).map { .init(body: number, spot: $0.spot) })
            for call in reading.calls where call.needs != [] && !cleared.contains(call.spot) {
                let waits = gathering.pending[number]?.contains(call.spot) ?? false
                let callees = call.callees.flatMap { gathering.owners[$0] ?? [] }
                guard callees.contains(where: { traps[$0] }) else { continue }
                if let one = self.verdict(on: call) {
                    verdict.safe = verdict.safe && one.safe
                    verdict.ways += one.ways
                    if !one.safe { verdict.take(waits ? [.init(body: number, spot: call.spot)] : one.causes) }
                } else {
                    verdict.safe = false
                    verdict.ways += gathering.reached(call, shown)
                    verdict.take(waits ? [.init(body: number, spot: call.spot)] : gathering.causes(callees, traps))
                }
            }
            verdict.ways = verdict.ways.reduce(into: []) { ways, one in if ways.count < 16, !ways.contains(one) { ways.append(one) } }
            known[asked] = verdict
            return verdict
        }
    }

    extension Rule.Trap.Reading {
        static func again(_ body: Rule.Trap.Body, _ source: Rule.Trap.Source, _ values: Rule.Trap.Handed, _ index: Rule.Trap.Index) -> Self {
            var reading = Self(index: index, parameters: .init(body.parameters))
            reading.making = source.making
            reading.hidden = source.hidden
            reading.capturing = true
            reading.again = true
            var facts = Rule.Trap.Facts()
            for relation in source.state { facts.take(relation) }
            if let entry = source.entry {
                for (name, range) in entry.ranges {
                    facts.take(.from(name, range.low))
                    facts.take(.upTo(name, range.high))
                }
                for relation in entry.relations { facts.take(relation) }
            }
            reading.read(values.written(in: source.tree), facts: facts, handed: values, defaults: source.parameters)
            return reading
        }
    }
#endif
