#if Command
    internal import Path
    internal import Rule
    internal import Rule_Reason

    extension Rule.Trap.Listing {
        struct Record {
            let gathering: Gathering
            let texts: [Rule.Trap.File: Rule.Trap.Text]
            let near: [Swift.String: Swift.Set<Swift.String>]
            private let hashes: [Swift.UInt64]
            private var lower: Gathering
            private var live: [Swift.Bool]
            private(set) var reasons: [Rule.Trap.Site: Rule.Reason] = [:]

            init(
                _ gathering: Gathering,
                texts: [Rule.Trap.File: Rule.Trap.Text],
                reasons: [Swift.String: [Rule.Reason]]
            ) {
                self.gathering = gathering
                self.texts = texts
                near = gathering.near()
                hashes = gathering.bodies.map { body in
                    Self.hash(body.expanded ? body.usr : texts[.init(package: body.package, path: body.file)]?.quoted(body.start, body.end) ?? "")
                }
                lower = gathering
                live = gathering.trapping(passed: false, near: near)
                match(reasons)
            }
        }
    }

    extension Rule.Trap.Listing.Record {
        private mutating func match(_ written: [Swift.String: [Rule.Reason]]) {
            let named = written.mapValues { Swift.Dictionary(grouping: $0, by: \.place.name) }
            let candidates = gathering.bodies.indices.flatMap { number -> [(site: Rule.Trap.Site, found: Rule.Trap.Found, reasons: [Rule.Reason])] in
                let body = gathering.bodies[number]
                guard let known = named[body.package] else { return [] }
                return (body.found + body.calls).compactMap { found in
                    guard !found.expanded, let reasons = known[Self.name(found, in: body)] else { return nil }
                    return (.init(body: number, spot: found.spot), found, reasons)
                }
            }
            guard !candidates.isEmpty else { return }
            for _ in 0...candidates.count {
                var next: [Rule.Trap.Site: Rule.Reason] = [:]
                for candidate in candidates {
                    let place = place(candidate.found, in: candidate.site.body)
                    let same = candidate.reasons.filter { $0.place == place }
                    if let reason = same.first(where: { $0.unagreed == nil }) ?? same.first { next[candidate.site] = reason }
                }
                if next == reasons { return }
                reasons = next
                lower = gathering.without(sites { $0.claim == .safe })
                live = lower.trapping(passed: false, near: near)
            }
        }

        func sites(_ holds: (Rule.Reason) -> Swift.Bool) -> [Swift.Int: Swift.Set<Rule.Trap.Spot>] {
            reasons.reduce(into: [:]) { sites, one in
                if holds(one.value) { sites[one.key.body, default: []].insert(one.key.spot) }
            }
        }

        private static func name(_ found: Rule.Trap.Found, in body: Rule.Trap.Body) -> Swift.String {
            Rule.Reason.Place([body.file.description, body.name, found.kind.rawValue], code: []).name
        }

        func place(_ found: Rule.Trap.Found, in number: Swift.Int) -> Rule.Reason.Place {
            let body = gathering.bodies[number]
            let text = texts[.init(package: body.package, path: body.file)]
            let kind = found.kind.rawValue
            return .init(
                [body.file.description, body.name, kind],
                code: [
                    kind, text?.quoted(found.start, found.end) ?? "", "\(found.start - body.start)", text?.quoted(body.start, body.end) ?? "",
                    "\(found.callees.isEmpty ? 0 : beneath(found, in: number))",
                ]
            )
        }

        private func beneath(_ call: Rule.Trap.Found, in number: Swift.Int) -> Swift.UInt64 {
            var seen: Swift.Set<Swift.Int> = []
            var waiting = called(call, in: number)
            while let next = waiting.popLast() {
                guard seen.insert(next).inserted else { continue }
                for call in lower.bodies[next].calls where call.needs != [] { waiting += called(call, in: next) }
            }
            return Self.hash(seen.map { hashes[$0] }.sorted().map(\.description).joined(separator: " "))
        }

        private func called(_ call: Rule.Trap.Found, in number: Swift.Int) -> [Swift.Int] {
            let reach = near[lower.bodies[number].module] ?? []
            return call.callees.flatMap { lower.owners[$0] ?? [] }.filter { live[$0] && reach.contains(lower.bodies[$0].module) }
        }

        private static func hash(_ text: Swift.String) -> Swift.UInt64 {
            text.utf8.reduce(14_695_981_039_346_656_037) { ($0 ^ Swift.UInt64($1)) &* 1_099_511_628_211 }
        }
    }
#endif
