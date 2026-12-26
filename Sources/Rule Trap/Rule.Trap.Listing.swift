#if Command
    internal import Path
    package import Rule
    package import Rule_Reason

    extension Rule.Trap {
        package struct Listing {
            package let places: [Rule.Trap]
            package let undecided: [Rule.Trap]
            package let waiting: [Rule.Trap]
            package let stated: [Rule.Trap]
            package let harmless: [Rule.Trap]
            package let below: Swift.Int
        }
    }

    extension Rule.Trap.Listing {
        package static func of(_ modules: [Rule.Trap.Module], reasons: [Swift.String: [Rule.Reason]] = [:]) -> Rule.Trap.Listing {
            var reader = Reader()
            for module in modules { reader.add(module) }
            return reader.listing(reasons: reasons)
        }

        package static var most: Swift.Int { 16 }

        package var all: [Rule.Trap] { places + undecided + waiting + stated + harmless }
    }

    extension Rule.Trap.Listing {
        init(_ gathering: Gathering, texts: [Rule.Trap.File: Rule.Trap.Text], reasons: [Swift.String: [Rule.Reason]]) {
            let record = Record(gathering, texts: texts, reasons: reasons)
            let recorded = Swift.Set(record.sites { $0.unagreed == nil && $0.claim == .precondition }.keys.filter { gathering.bodies[$0].own })
            let pending = record.sites { $0.unagreed != nil }
            var counted = gathering.without(record.sites { $0.unagreed == nil && $0.claim == .safe })
            counted.pending = pending
            var scan = Scan(counted, recorded: recorded)
            var read = pending.isEmpty ? nil : Scan(counted.without(pending), recorded: recorded)
            var lists: [List: [Rule.Trap]] = [:]
            var seen: Swift.Set<Swift.String> = []
            for (number, body) in gathering.bodies.enumerated() where body.own {
                guard let text = texts[.init(package: body.package, path: body.file)] else { continue }
                var found: [(found: Rule.Trap.Found, causes: [Rule.Trap.Site], waits: Swift.Bool)] = body.found.filter { !$0.carried }.map { ($0, [], false) }
                for call in body.calls {
                    guard let place = scan.place(call, in: number) else { continue }
                    let written = record.reasons[.init(body: number, spot: call.spot)] != nil
                    let waits = !written && read != nil && read?.place(call, in: number) == nil
                    let unread = place.causes.filter { pending[$0.body]?.contains($0.spot) ?? false }
                    let causes = waits ? unread : place.causes.filter { !unread.contains($0) } + unread
                    found.append((place.found, causes, waits))
                }
                for one in found.sorted(by: { ($0.found.start, $0.found.kind.rawValue) < ($1.found.start, $1.found.kind.rawValue) }) where !one.found.expanded {
                    let place = scan.untested(one.found, in: number)
                    let code = text.quoted(place.start, place.end)
                    guard !code.isEmpty, seen.insert("\(body.file):\(place.start):\(place.end):\(place.kind.rawValue)").inserted else { continue }
                    let position = text.position(place.start)
                    let trap = Rule.Trap(
                        kind: place.kind,
                        file: body.file,
                        line: position.line,
                        column: position.column,
                        code: code,
                        reason: place.reason,
                        place: record.place(place, in: number),
                        causes: one.causes.compactMap { gathering.cause($0, record) }
                    )
                    let reason = record.reasons[.init(body: number, spot: place.spot)].flatMap { $0.unagreed == nil ? $0 : nil }
                    let list: List =
                        switch reason?.claim {
                        case .safe: .harmless
                        case .precondition: .stated
                        default: one.waits ? .waiting : place.shown != nil ? .places : .undecided
                        }
                    lists[list, default: []].append(trap)
                }
            }
            func sorted(_ list: List) -> [Rule.Trap] {
                (lists[list] ?? []).sorted { ($0.file.description, $0.line, $0.column, $0.kind.rawValue) < ($1.file.description, $1.line, $1.column, $1.kind.rawValue) }
            }
            self.init(
                places: sorted(.places),
                undecided: sorted(.undecided),
                waiting: sorted(.waiting),
                stated: sorted(.stated),
                harmless: sorted(.harmless),
                below: record.reasons.count { !gathering.bodies[$0.key.body].own && $0.value.unagreed == nil }
            )
        }
    }
#endif
