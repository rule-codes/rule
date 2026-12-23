#if Command
    import Rule
    import Rule_Composition

    extension Rule.Application.Tag {
        struct Table: Swift.Sendable, Swift.Equatable {
            var version: Swift.String
            var rows: [Row]
        }
    }

    extension Rule.Application.Tag.Table {
        init(
            version: Swift.String,
            snapshot: [Rule.Application.Tag.Pin],
            takes: [Swift.String: Swift.Set<Swift.String>],
            reasons: [Swift.String: [Swift.String]]
        ) {
            let closure = Rule.Application.Tag.Closure(snapshot: snapshot, takes: takes)
            let ready = Swift.Set(closure.rows.filter { (reasons[$0] ?? []).isEmpty })
            let may = closure.settled(among: ready)
            var rows: [Rule.Application.Tag.Row] = []
            for pin in snapshot.sorted(by: { $0.name < $1.name }) {
                var row = Rule.Application.Tag.Row(pin: pin, reasons: reasons[pin.name] ?? [])
                if pin.role == .row {
                    row.open = closure.open(of: pin.name)
                    if row.open.isEmpty {
                        row.waits = closure.reach(of: pin.name).filter { closure.roles[$0] == .row && !may.contains($0) }.sorted()
                    }
                }
                rows.append(row)
            }
            self.init(version: version, rows: rows)
        }

        static func reasons(
            of snapshot: [Rule.Application.Tag.Pin],
            results: [Rule::Rule.Composition.Result],
            readiness: Rule.Application.Tag.Readiness,
            manifests: [Swift.String: [Swift.String]]
        ) -> [Swift.String: [Swift.String]] {
            var reasons: [Swift.String: [Swift.String]] = [:]
            let named = Dictionary(results.map { ("\($0.name)", $0) }, uniquingKeysWith: { first, _ in first })
            for pin in snapshot {
                var found: [Swift.String] = []
                if let result = named[pin.name] {
                    if result.state.failed { found.append("the composition: \(result.state.rawValue): \(result.detail)") }
                } else {
                    found.append("the composition gave it no result")
                }
                if pin.role == .row {
                    found += readiness.missing(pin.name, at: pin.sha)
                    found += manifests[pin.name] ?? []
                }
                reasons[pin.name] = found
            }
            return reasons
        }

        var wanted: [Rule.Application.Tag.Row] { rows.filter { $0.pin.role == .row } }

        var summary: Swift.String {
            let wanted = wanted
            var text = "\(wanted.filter(\.closed).count) of \(wanted.count) rows are closed; \(wanted.filter(\.may).count) may be tagged \(version)"
            let released = rows.filter { $0.pin.role == .released }.count
            let outside = rows.filter { $0.pin.role == .outside }.count
            if released > 0 { text += "; \(released) more have the tag already" }
            if outside > 0 { text += "; \(outside) more have no tag and are not in the set" }
            return text
        }

        var lines: [Swift.String] { rows.map { $0.line(version) } + [summary] }
    }
#endif
