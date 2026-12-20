package import Rule

extension Rule {
    package enum Readme {}
}

extension Rule.Readme {
    package static let listed: Swift.Set<Swift.String> = ["struct", "enum", "class", "actor", "protocol", "typealias", "macro"]

    package static func render(
        repository: Swift.String,
        row: Rule.Inventory.Row?,
        manifest: Manifest,
        interface: Interface?,
        contracts: [Contract] = [],
        offer: Offer? = nil,
        laws: Laws,
        existing: Swift.String? = nil,
        earlier: Swift.String? = nil
    ) -> Swift.String {
        let name = repository.split(separator: "/").last.map(Swift.String.init) ?? repository
        var lines: [Swift.String] = ["# \(name)", ""]
        if let vendor = row?.vendor, !vendor.isEmpty { lines += [unofficial(vendor), ""] }
        if let description = row?.description, !description.isEmpty { lines += [description, ""] }
        if let kind = row?.kind, !kind.isEmpty { lines += ["Class: \(kind).", ""] }
        func section(_ title: Swift.String, _ items: [Swift.String]) {
            guard !items.isEmpty else { return }
            lines += ["## \(title)", ""] + items.map { "- \($0)" } + [""]
        }
        if row?.visibility != "private" { lines += [licence(offer), ""] }
        section("Install", install(repository: repository, package: name, manifest: manifest))
        if let clash = row?.clash, !clash.isEmpty, let module = manifest.module { lines += [beside(module: module, clash), ""] }
        section("Products", manifest.products.map { "\(code($0.name)) (\($0.kind))" })
        section("Traits", manifest.traits.map { code($0) })
        section("Platforms", manifest.platforms)
        if let interface {
            let modules = interface.modules.map { module in
                (module.name, module.symbols.filter { listed.contains($0.kind) }.sorted { $0.name < $1.name })
            }
            .filter { !$0.1.isEmpty }
            if !modules.isEmpty {
                lines += ["## Interface", ""]
                for (module, symbols) in modules {
                    lines += ["### \(module)", ""] + symbols.map { "- \(code($0.name)) (\($0.kind))" } + [""]
                }
            }
        }
        if !contracts.isEmpty {
            lines += ["## Operations", ""]
            for contract in contracts {
                lines += ["### \(code(contract.name))", ""]
                for operation in contract.operations {
                    let route = [operation.method, operation.path].compactMap(\.self).joined(separator: " ")
                    lines.append(route.isEmpty ? "- \(code(operation.name))" : "- \(code(operation.name)): \(code(route))")
                }
                lines.append("")
            }
        }
        section("Laws", laws.functions.map { code($0.name) } + unstated(in: existing, laws: laws))
        if let kept = notice(in: existing) ?? notice(in: earlier) { lines += [kept, ""] }
        while lines.last?.isEmpty == true { lines.removeLast() }
        return lines.joined(separator: "\n") + "\n"
    }
}

extension Rule.Readme {
    package static func code(_ text: Swift.String) -> Swift.String {
        var longest = 0
        var run = 0
        for character in text {
            run = character == "`" ? run + 1 : 0
            longest = max(longest, run)
        }
        let fence = Swift.String(repeating: "`", count: longest + 1)
        let pad = text.hasPrefix("`") || text.hasSuffix("`") ? " " : ""
        return fence + pad + text + pad + fence
    }
}

extension Rule.Readme {
    package static func findings(
        existing: Swift.String?,
        generated: Swift.String,
        interface: Interface?,
        laws: Laws,
        earlier: Swift.String? = nil
    ) -> [Finding] {
        var findings: [Finding] = []
        if existing != generated { findings.append(.differs) }
        if notice(in: existing) == nil, notice(in: earlier) != nil { findings.append(.noticeLost) }
        for name in interface?.protocols.sorted() ?? [] where !laws.covers(protocol: name) {
            findings.append(.unlawful(protocol: name))
        }
        for bullet in unstated(in: existing, laws: laws) { findings.append(.unstated(bullet: bullet)) }
        return findings
    }

    package static func unstated(in existing: Swift.String?, laws: Laws) -> [Swift.String] {
        let named = Swift.Set(laws.functions.map { code($0.name) })
        var byWord: [Swift.String: Swift.Set<Swift.Int>] = [:]
        for (index, statement) in laws.statements.enumerated() {
            for word in words(statement) { byWord[word, default: []].insert(index) }
        }
        return bullets(in: existing ?? "").filter { bullet in
            guard !named.contains(bullet) else { return false }
            let near = words(bullet).reduce(into: Swift.Set<Swift.Int>()) { $0.formUnion(byWord[$1] ?? []) }
            return !near.contains { states(laws.statements[$0], bullet) != nil }
        }
    }

    package static func state(of findings: [Finding], measured: Swift.Bool) -> Swift.String {
        findings.isEmpty ? (measured ? "green" : "not measured") : "red"
    }

    package static func bullets(in text: Swift.String) -> [Swift.String] {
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

    package static let heading: Swift.String = "## Notice"

    package static func notice(in text: Swift.String?) -> Swift.String? {
        var kept: [Substring] = []
        var inside = false
        for line in (text ?? "").split(separator: "\n", omittingEmptySubsequences: false) {
            if line.hasPrefix("## ") { inside = line.trimmingSuffix(while: { $0 == " " }) == heading }
            if inside { kept.append(line) }
        }
        while kept.last?.allSatisfy({ $0 == " " }) == true { kept.removeLast() }
        return kept.isEmpty ? nil : kept.joined(separator: "\n")
    }

    package static func states(_ statement: Swift.String, _ bullet: Swift.String) -> Match? {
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

extension Rule.Readme {
    package static let commercial: Swift.String = "https://rule.codes/licence"

    package static func licence(_ offer: Offer?) -> Swift.String {
        let price = offer?.price.map { ", from \($0) a year" } ?? ""
        return "Licence: AGPL 3.0 only, or the [commercial licence](\(commercial))\(price)."
    }

    package static func unofficial(_ vendor: Swift.String) -> Swift.String {
        "An unofficial interface for the \(vendor) API. Not affiliated with \(vendor)."
    }

    package static func beside(module: Swift.String, _ clash: Swift.String) -> Swift.String {
        "Module \(code(module)) cannot be linked into one app beside \(clash)."
    }

    package static func install(repository: Swift.String, package: Swift.String, manifest: Manifest) -> [Swift.String] {
        let libraries = manifest.libraries
        guard !libraries.isEmpty else { return [] }
        return [code(".package(url: \"https://github.com/\(repository)\", branch: \"main\")")]
            + libraries.map { code(".product(name: \"\($0)\", package: \"\(package)\")") }
    }
}
