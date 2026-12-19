package import Lint

extension Lint.Seam {

    package struct Site: Sendable {
        package let target: Swift::String?
        package let isHost: Swift::Bool
        package let module: Swift::String
        package let entry: Lint.Source.Index.Import
        package let manifest: Lint.Seam.Manifest
    }
}

extension Lint.Seam {

    package static func observation(
        of source: borrowing Lint.Source.Parsed,
        severity: Diagnostic.Severity,
        identifier: Swift::String,
        message: (Site) -> Swift::String?
    ) -> Lint.Rule.Observation {
        guard let prefix = Manifest.prefix(of: source.path.underlying) else {
            return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
        }
        let manifest = Manifest.read(source.tree, nested: !prefix.isEmpty)
        if let shape = manifest.unsupported {
            return Lint.Rule.Observation(findings: [], coverage: .unmeasured(.unsupportedSourceShape(shape)))
        }
        let root = Swift::String(source.file.name.path.dropLast(Manifest.name.count))
        var findings: [Diagnostic.Record] = []
        for key in source.index.imports.keys.sorted() where key.underlying.hasPrefix(prefix) {
            let path = Swift::String(key.underlying.dropFirst(prefix.count))
            let isHost = path.hasPrefix("Hosts/")
            let target = Manifest.target(of: path, in: manifest)
            guard isHost || target != nil else { continue }
            for entry in source.index.imports[key] ?? [] {
                let module = entry.module.split(separator: ".").first.map(Swift::String.init) ?? entry.module
                let site = Site(target: target, isHost: isHost, module: module, entry: entry, manifest: manifest)
                guard let text = message(site) else { continue }
                findings.append(
                    Diagnostic.Record(
                        location: Source.Location(fileID: root + path, filePath: root + path, line: entry.line, column: 1),
                        severity: severity,
                        identifier: identifier,
                        message: text
                    )
                )
            }
        }
        return Lint.Rule.Observation(findings: findings, coverage: .measured)
    }
}
