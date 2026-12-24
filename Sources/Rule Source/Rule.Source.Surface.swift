#if Command
    package import Rule
    internal import SwiftParser
    internal import SwiftSyntax

    extension Rule.Source {
        package enum Surface {}
    }

    extension Rule.Source.Surface {
        package static func upstream(
            of files: [(path: Swift.String, text: Swift.String)]
        ) -> Rule.Repository.Standing.Upstream {
            var upstream = Rule.Repository.Standing.Upstream()
            var conformances = Conformances()
            for file in files {
                let tree = Parser.parse(source: file.text)
                var walker = Walker()
                walker.walk(tree.statements, in: .file)
                conformances.read(Syntax(tree))
                upstream.locks.formUnion(Locks(of: Syntax(tree)).owners)
                upstream.requirements.formUnion(walker.requirements)
                for declaration in walker.declarations {
                    upstream.declarations.insert(declaration.key)
                    if !declaration.renames.isEmpty { upstream.renamed.insert(declaration.key) }
                }
                guard let target = target(of: file.path) else { continue }
                upstream.targets.insert(target)
                upstream.imports[target, default: []].formUnion(walker.imports.map(\.module))
            }
            upstream.inherits = conformances.inherits
            return upstream
        }

        static func target(of path: Swift.String) -> Swift.String? {
            let components = path.split(separator: "/")
            guard components.count > 2, components[0] == "Sources" else { return nil }
            return Swift.String(components[1])
        }
    }
#endif
