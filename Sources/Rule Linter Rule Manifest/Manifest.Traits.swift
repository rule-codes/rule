#if Command
    internal import Product_Macro
    internal import SwiftParser
    internal import SwiftSyntax

    extension Manifest {
        @Memberwise
        package struct Traits: Sendable, Equatable {
            package var dependencies: [Dependency]
        }
    }

    extension Manifest.Traits {
        package func dependency(_ identity: Swift::String) -> Dependency? {
            dependencies.first { $0.identity == identity.lowercased() }
        }
    }

    extension Manifest.Traits {
        package func written(into source: Swift::String) -> (text: Swift::String, changes: [Change]) {
            let tree = Parser.parse(source: source)
            let visitor = Manifest.Traits.Visitor(tree: tree)
            var edits: [(start: Swift::Int, end: Swift::Int, text: Swift::String)] = []
            var changes: [Change] = []
            for declaration in visitor.declarations {
                guard let dependency = dependency(declaration.identity) else { continue }
                let named = declaration.traits?.names ?? ["default"]
                let repaired = dependency.repaired(named)
                guard repaired != named else { continue }
                let removed = named.filter { !repaired.contains($0) }
                let added = repaired.filter { !named.contains($0) }
                changes.append(.init(identity: declaration.identity, added: added, removed: removed))
                if let traits = declaration.traits {
                    let kept = traits.elements.filter { !removed.contains($0.name) }.map(\.text)
                    let list = "[" + (kept + added.map { "\"\($0)\"" }).joined(separator: ", ") + "]"
                    edits.append((traits.start, traits.end, list))
                } else {
                    let list = "[" + repaired.map { "\"\($0)\"" }.joined(separator: ", ") + "]"
                    edits.append((declaration.end, declaration.end, ", traits: " + list))
                }
            }
            var bytes = Swift::Array(source.utf8)
            for edit in edits.sorted(by: { $0.start > $1.start }) {
                bytes.replaceSubrange(edit.start..<edit.end, with: Swift::Array(edit.text.utf8))
            }
            return (Swift::String(decoding: bytes, as: Swift::UTF8.self), changes)
        }
    }
#endif
