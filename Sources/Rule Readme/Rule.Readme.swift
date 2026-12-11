public import Rule

extension Rule {
    public enum Readme {}
}

extension Rule.Readme {
    public static let listed: Swift.Set<Swift.String> = ["struct", "enum", "class", "actor", "protocol", "typealias", "macro"]

    public static func render(
        repository: Swift.String,
        row: Rule.Inventory.Row?,
        manifest: Manifest,
        interface: Interface?,
        contracts: [Contract] = [],
        laws: Laws,
        existing: Swift.String? = nil
    ) -> Swift.String {
        let name = repository.split(separator: "/").last.map(Swift.String.init) ?? repository
        var lines: [Swift.String] = ["# \(name)", ""]
        if let description = row?.description, !description.isEmpty { lines += [description, ""] }
        if let kind = row?.kind, !kind.isEmpty { lines += ["Class: \(kind).", ""] }
        func section(_ title: Swift.String, _ items: [Swift.String]) {
            guard !items.isEmpty else { return }
            lines += ["## \(title)", ""] + items.map { "- \($0)" } + [""]
        }
        section("Products", manifest.products.map { "`\($0.name)` (\($0.kind))" })
        section("Traits", manifest.traits.map { "`\($0)`" })
        section("Platforms", manifest.platforms)
        if let interface {
            let modules = interface.modules.map { module in
                (module.name, module.symbols.filter { listed.contains($0.kind) }.sorted { $0.name < $1.name })
            }
            .filter { !$0.1.isEmpty }
            if !modules.isEmpty {
                lines += ["## Interface", ""]
                for (module, symbols) in modules {
                    lines += ["### \(module)", ""] + symbols.map { "- `\($0.name)` (\($0.kind))" } + [""]
                }
            }
        }
        if !contracts.isEmpty {
            lines += ["## Operations", ""]
            for contract in contracts {
                lines += ["### `\(contract.name)`", ""]
                for operation in contract.operations {
                    let route = [operation.method, operation.path].compactMap(\.self).joined(separator: " ")
                    lines.append(route.isEmpty ? "- `\(operation.name)`" : "- `\(operation.name)`: `\(route)`")
                }
                lines.append("")
            }
        }
        section("Laws", laws.functions.map { "`\($0.name)`" } + unstated(in: existing, laws: laws))
        while lines.last == "" { lines.removeLast() }
        return lines.joined(separator: "\n") + "\n"
    }
}
