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
        results: [Rule::Rule.Composition.Result],
        readiness: Rule.Application.Tag.Readiness,
        existing: Swift.Set<Swift.String>
    ) {
        var rows: [Rule.Application.Tag.Row] = []
        for pin in snapshot.sorted(by: { $0.name < $1.name }) {
            var reasons: [Swift.String] = []
            if let result = results.first(where: { "\($0.name)" == pin.name }) {
                if result.state.failed { reasons.append("the composition: \(result.state.rawValue): \(result.detail)") }
            } else {
                reasons.append("the composition gave it no result")
            }
            if pin.tagged {
                reasons += readiness.missing(pin.name, at: pin.sha)
                if existing.contains(pin.name) { reasons.append("it has the tag \(version) already") }
            }
            rows.append(.init(pin: pin, reasons: reasons))
        }
        self.init(version: version, rows: rows)
    }

    var tags: [Rule.Application.Tag.Pin] {
        guard rows.allSatisfy(\.reasons.isEmpty) else { return [] }
        return rows.map(\.pin).filter(\.tagged)
    }

    var summary: Swift.String {
        let wanted = rows.filter(\.pin.tagged)
        let may = wanted.filter(\.may).count
        let pinned = rows.count - wanted.count
        let failing = rows.filter { !$0.pin.tagged && !$0.reasons.isEmpty }.count
        var text = "\(may) of \(wanted.count) repositories may be tagged \(version)"
        if pinned > 0 { text += "; \(pinned) more are pinned for the check, \(failing) of them failing" }
        return text + (tags.isEmpty ? "; no tag is made for any" : "; every one may")
    }

    var lines: [Swift.String] { rows.map(\.line) + [summary] }
}
