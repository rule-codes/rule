#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum NamingModuleSelectorImports {}

    extension NamingModuleSelectorImports {
        static func names(in tree: SourceFileSyntax) -> Swift::Set<Swift::String> {
            var names: Swift::Set<Swift::String> = []
            for node in Lint.Syntax.collect(ImportDeclSyntax.self, in: tree) {
                if let module = node.path.first?.name.text, module.contains("_"), !isSpecificationNamespace(module) {
                    names.insert(module)
                }
            }
            return names
        }

        static func modules(
            among names: Swift::Set<Swift::String>,
            types: Swift::Set<Swift::String>,
            index: Lint.Source.Index
        ) -> Swift::Set<Swift::String> {
            let namespaces = index.kinds.keys.compactMap { key -> Swift::String? in
                let components = key.split(separator: ".")
                return components.count == 2 ? Swift::String(components[0]) : nil
            }
            return names.subtracting(types).subtracting(namespaces)
        }

        static func shown(_ modules: Swift::Set<Swift::String>, in text: Swift::String) -> Swift::Set<Swift::String> {
            modules.filter { module in
                text.contains("\(module)::\(module).")
                    || text.contains("extension \(module) ")
                    || text.contains("extension \(module)::\(module)")
            }
        }

        static func isSpecificationNamespace(_ module: Swift::String) -> Swift::Bool {
            guard let last = module.split(separator: "_").last, module.split(separator: "_").count > 1
            else { return false }
            return last.allSatisfy(\.isNumber)
        }
    }
#endif
