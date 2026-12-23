#if Command
    internal import File_System
    package import Lint
    package import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftParser
    package import SwiftSyntax
    internal import Synchronization

    extension Lint.Feature {
        package enum Computed {}
    }

    extension Lint.Feature.Computed {
        package static func names(_ source: borrowing Lint.Source.Parsed) -> Swift::Set<Swift::String> {
            var names = names(in: source.tree)
            if let root = Lint.Rule.Scope.File.root(of: source) { names.formUnion(cached(root: root)) }
            return names
        }

        package static func names(in tree: SourceFileSyntax) -> Swift::Set<Swift::String> {
            Swift::Set(
                Lint.Syntax.collect(PatternBindingSyntax.self, in: tree, where: { isComputed($0) && isInState($0) })
                    .compactMap { $0.pattern.as(IdentifierPatternSyntax.self)?.identifier.text }
            )
        }

        package static func isComputed(_ binding: PatternBindingSyntax) -> Swift::Bool {
            guard binding.initializer == nil, let block = binding.accessorBlock else { return false }
            switch block.accessors {
            case .getter: return true

            case .accessors(let list):
                return list.contains { ["get", "_read"].contains($0.accessorSpecifier.text) }
            }
        }

        package static func isInState(_ node: some SyntaxProtocol) -> Swift::Bool {
            var current = node.parent
            while let parent = current {
                if let type = Lint.Scope.Declaration.nominal(parent) { return type.is(StructDeclSyntax.self) && type.name.text == "State" }
                if let type = parent.as(ExtensionDeclSyntax.self) {
                    let name = type.extendedType.trimmedDescription
                    return name == "State" || name.hasSuffix(".State")
                }
                current = parent.parent
            }
            return false
        }

        // SAFETY: guards a per-root computed-names cache shared by synchronous lint rule checks running in parallel.
        static let cache = Mutex<[Swift::String: Swift::Set<Swift::String>]>([:])

        static func cached(root: Swift::String) -> Swift::Set<Swift::String> {
            if let hit = cache.withLock({ $0[root] }) { return hit }
            var names: Swift::Set<Swift::String> = []
            let directory: File.Directory
            do throws(File.Path.Error) {
                directory = try File.Directory(validating: root)
            } catch {
                return names
            }
            for path in Lint.Rule.Scope.File.sources(under: directory) {
                guard let text = Lint.Rule.Scope.File.text(at: path) else { continue }
                names.formUnion(Self.names(in: Parser.parse(source: text)))
            }
            cache.withLock { $0[root] = names }
            return names
        }
    }

    extension Lint.Feature.Computed {
    }
#endif
