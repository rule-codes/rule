public import Rule

extension Rule.Readme {
    public static func findings(
        existing: Swift.String?,
        generated: Swift.String,
        interface: Interface?,
        laws: Laws
    ) -> [Finding] {
        var findings: [Finding] = []
        if existing != generated { findings.append(.differs) }
        for name in interface?.protocols.sorted() ?? [] where !laws.covers(protocol: name) {
            findings.append(.unlawful(protocol: name))
        }
        for bullet in unstated(in: existing, laws: laws) { findings.append(.unstated(bullet: bullet)) }
        return findings
    }

    public static func unstated(in existing: Swift.String?, laws: Laws) -> [Swift.String] {
        let named = Swift.Set(laws.functions.map { code($0.name) })
        return bullets(in: existing ?? "").filter { bullet in
            !named.contains(bullet) && !laws.statements.contains { states($0, bullet) != nil }
        }
    }

    public static func state(of findings: [Finding], measured: Swift.Bool) -> Swift.String {
        findings.isEmpty ? (measured ? "green" : "not measured") : "red"
    }

    public static func bullets(in text: Swift.String) -> [Swift.String] {
        var bullets: [Swift.String] = []
        var inside = false
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.hasPrefix("## ") {
                inside = line.trimmingSuffix(while: { $0 == " " }) == "## Laws"
                continue
            }
            guard inside else { continue }
            if line.hasPrefix("- ") {
                bullets.append(Swift.String(line.dropFirst(2)))
            } else if line.hasPrefix(" "), !line.allSatisfy({ $0 == " " }), !bullets.isEmpty {
                bullets[bullets.endIndex - 1] += " " + line.drop { $0 == " " }
            }
        }
        return bullets
    }

    public static func states(_ statement: Swift.String, _ bullet: Swift.String) -> Match? {
        let said = words(statement)
        let written = words(bullet)
        guard !said.isEmpty else { return nil }
        if " \(written.joined(separator: " ")) ".contains(" \(said.joined(separator: " ")) ") { return .strict }
        let long = Swift.Set(said.filter { $0.count >= 4 })
        let held = long.intersection(written)
        return long.count >= 2 && held.count * 5 >= long.count * 3 ? .loose : nil
    }

    static func words(_ text: Swift.String) -> [Swift.String] {
        text.lowercased().split { !($0.isLetter || $0.isNumber) }.map(Swift.String.init)
    }
}

extension Substring {
    fileprivate func trimmingSuffix(while predicate: (Character) -> Swift.Bool) -> Substring {
        var end = endIndex
        while end > startIndex, predicate(self[index(before: end)]) { end = index(before: end) }
        return self[startIndex..<end]
    }
}
