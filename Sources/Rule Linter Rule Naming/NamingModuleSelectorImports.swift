internal import Lint
internal import SwiftSyntax

internal final class NamingModuleSelectorImports: SyntaxVisitor {
    var names: Swift::Set<Swift::String> = []

    override func visit(_ node: ImportDeclSyntax) -> SyntaxVisitorContinueKind {
        if let module = node.path.first?.name.text, module.contains("_"),
            !Self.isSpecificationNamespace(module)
        {
            names.insert(module)
        }
        return .skipChildren
    }
}

extension NamingModuleSelectorImports {
    static func shown(_ modules: Swift::Set<Swift::String>, in text: Swift::String) -> Swift::Set<Swift::String> {
        modules.filter { module in
            text.contains("\(module)::\(module).")
                || text.contains("extension \(module) ") || text.contains("extension \(module).")
                || text.contains("extension \(module)::\(module)")
        }
    }

    static func isSpecificationNamespace(_ module: Swift::String) -> Swift::Bool {
        guard let last = module.split(separator: "_").last, module.split(separator: "_").count > 1
        else { return false }
        return last.allSatisfy(\.isNumber)
    }
}
