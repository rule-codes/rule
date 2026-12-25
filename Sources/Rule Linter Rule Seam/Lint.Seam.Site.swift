#if Command
    package import Lint
    package import Lint_Place
    internal import Path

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
            guard let prefix = Manifest.prefix(of: source.path) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let manifest = Manifest.read(source.tree, nested: !prefix.isEmpty)
            if let shape = manifest.unsupported {
                return Lint.Rule.Observation(findings: [], coverage: .unmeasured(.unsupportedSourceShape(shape)))
            }
            let root = Swift::String(source.file.name.id.dropLast(Manifest.name.count))
            var findings: [Diagnostic.Record] = []
            for key in source.index.imports.keys.sorted(by: { $0.portable < $1.portable }) where key.portable.hasPrefix(prefix) {
                let path = Swift::String(key.portable.dropFirst(prefix.count))
                let isHost = path.hasPrefix("Hosts/")
                let target = Path::Path(checking: path).flatMap { Manifest.target(of: $0, in: manifest) }
                guard isHost || target != nil else { continue }
                for entry in source.index.imports[key] ?? [] {
                    let module = entry.module.split(separator: ".").first.map(Swift::String.init) ?? entry.module
                    let site = Site(target: target, isHost: isHost, module: module, entry: entry, manifest: manifest)
                    guard let text = message(site) else { continue }
                    let file: Path
                    do throws(Path.Error) {
                        file = try Path(validating: root + path)
                    } catch {
                        return Lint.Rule.Observation(findings: [], coverage: .unmeasured(.unsupportedSourceShape("\(root + path): \(error)")))
                    }
                    findings.append(
                        Diagnostic.Record(
                            location: Source.Location(fileID: root + path, filePath: file, line: entry.line, column: 1),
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
#endif
