import Rule

extension Rule.Sweep.Expectations {
    struct Change: Sendable, Hashable {
        var path: Swift.String
        var created: Swift.Bool
        var hunks: [Hunk]
    }
}

extension Rule.Sweep.Expectations.Change {
    var tested: Swift.Bool {
        path.hasSuffix(".swift") && path.split(separator: "/").dropLast().contains { $0.hasSuffix("Tests") }
    }

    var reference: Swift.Bool {
        path.split(separator: "/").dropLast().contains("__Snapshots__")
    }
}

extension Rule.Sweep.Expectations.Change {
    static func parse(_ patch: Swift.String) -> [Self] {
        var changes: [Self] = []
        var change: Self?
        var hunk: Rule.Sweep.Expectations.Hunk?
        var old = 0
        var new = 0
        func close() {
            if let finished = hunk { change?.hunks.append(finished) }
            hunk = nil
        }
        for raw in patch.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = Swift.String(raw)
            if line.hasPrefix("diff --git a/") {
                close()
                if let finished = change { changes.append(finished) }
                let rest = line.dropFirst("diff --git a/".count)
                let length = (rest.count - " b/".count) / 2
                change = Self(path: Swift.String(rest.prefix(length)), created: false, hunks: [])
            } else if change == nil {
                continue
            } else if line.hasPrefix("new file mode") {
                change?.created = true
            } else if line.hasPrefix("@@ ") {
                close()
                let start = Self.start(of: line)
                old = start.old
                new = start.new
                hunk = Rule.Sweep.Expectations.Hunk(start: start.old, removed: [], added: [])
            } else if hunk == nil {
                continue
            } else if line.hasPrefix("-") {
                hunk?.removed.append(.init(number: old, text: Swift.String(line.dropFirst())))
                old += 1
            } else if line.hasPrefix("+") {
                hunk?.added.append(.init(number: new, text: Swift.String(line.dropFirst())))
                new += 1
            }
        }
        close()
        if let finished = change { changes.append(finished) }
        return changes
    }

    static func start(of header: Swift.String) -> (old: Swift.Int, new: Swift.Int) {
        let fields = header.split(separator: " ")
        func parse(_ field: Swift.Substring?) -> Swift.Int {
            guard let field else { return 0 }
            let parts = field.dropFirst().split(separator: ",")
            let first = Swift.Int(parts.first ?? "") ?? 0
            let count = parts.count > 1 ? Swift.Int(parts[1]) ?? 1 : 1
            return count == 0 ? first + 1 : first
        }
        return (parse(fields.count > 1 ? fields[1] : nil), parse(fields.count > 2 ? fields[2] : nil))
    }
}
