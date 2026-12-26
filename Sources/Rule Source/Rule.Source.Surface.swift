#if Command
    internal import Git
    package import Rule
    internal import SwiftParser
    internal import SwiftSyntax

    extension Rule.Source {
        package enum Surface {}
    }

    extension Rule.Source.Surface {
        package static func upstream(
            of files: [(path: Swift.String, text: Swift.String)],
            beside paths: [Swift.String] = []
        ) -> Rule.Repository.Standing.Upstream {
            var upstream = Rule.Repository.Standing.Upstream(files: Swift.Set(files.map(\.path) + paths))
            var conformances = Conformances()
            for file in files {
                let tree = Parser.parse(source: file.text)
                var walker = Walker()
                walker.walk(tree.statements, in: .file)
                conformances.read(Syntax(tree))
                let locks = Locks(of: Syntax(tree))
                upstream.locks.formUnion(locks.owners)
                upstream.stored.formUnion(locks.stored)
                var whole = Walker(every: true)
                whole.walk(tree.statements, in: .file)
                upstream.unexposed.formUnion(whole.declarations.map(\.key))
                upstream.requirements.formUnion(walker.requirements)
                upstream.parameters.formUnion(Parameters(of: Syntax(tree)).keys)
                for declaration in walker.declarations {
                    upstream.declarations.insert(declaration.key)
                    if !declaration.renames.isEmpty { upstream.renamed.insert(declaration.key) }
                }
                guard let target = Git.Path(rawValue: file.path).flatMap({ target(of: $0) }) else { continue }
                upstream.targets.insert(target)
                upstream.imports[target, default: []].formUnion(walker.imports.map(\.module))
            }
            upstream.inherits = conformances.inherits
            return upstream
        }

        static func lost(
            from before: [Swift.String],
            to after: [Swift.String],
            in upstream: Rule.Repository.Standing.Upstream
        ) -> Swift.Set<Swift.String> {
            func declared(_ texts: [Swift.String]) -> Swift.Set<Swift.String> {
                var keys: Swift.Set<Swift.String> = []
                for text in texts {
                    var walker = Walker()
                    walker.walk(Parser.parse(source: text).statements, in: .file)
                    keys.formUnion(walker.declarations.map(\.key))
                }
                return keys
            }
            let kept = declared(before).intersection(upstream.declarations)
            return kept.isEmpty ? [] : kept.subtracting(declared(after))
        }

        package static let folders = ["Sources", "Source", "src", "srcs"]

        static func target(of path: Git.Path) -> Swift.String? {
            let components = path.description.split(separator: "/")
            guard components.count > 2, folders.contains(Swift.String(components[0])) else { return nil }
            return Swift.String(components[1])
        }
    }
#endif
