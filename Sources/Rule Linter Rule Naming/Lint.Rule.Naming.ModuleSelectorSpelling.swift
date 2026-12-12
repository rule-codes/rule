public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `module selector spelling` = Lint.Rule(
        id: "module selector spelling",
        default: .warning,
        controls: [
            .init(
                id: "module selector spelling standard library type",
                source: "let value: Swift.String = \"\"\nstruct Failure: Swift.Error {}",
                path: "Sources/Naming Consumer/Value.swift",
                expectation: .clean
            ),
            .init(
                id: "module selector spelling selector-qualified namespace",
                source: "import W3C_XML\nlet element: W3C_XML::W3C_XML.Element? = nil\nlet kind = W3C_XML::W3C_XML.Element.self",
                path: "Sources/Naming Consumer/Value.swift",
                expectation: .clean
            ),
            .init(
                id: "module selector spelling unqualified unnumbered namespace",
                source: "import W3C_XML\nlet element: W3C_XML.Element? = nil",
                path: "Sources/Naming Consumer/Value.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "module selector spelling selector",
                source: "let value: Swift::String = \"\"",
                path: "Sources/Naming Consumer/Value.swift",
                expectation: .clean
            ),
            .init(
                id: "module selector spelling imported target module",
                source: "import Naming_Core\nlet value = Naming_Core.Value()",
                path: "Sources/Naming Consumer/Value.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "module selector spelling namespace type",
                source: "import Lint\nlet rule: Lint.Rule? = nil",
                path: "Sources/Naming Consumer/Value.swift",
                expectation: .clean
            ),
            .init(
                id: "module selector spelling package namespace type",
                source: "import Naming_Core\npublic enum Naming_Core {}\nlet value = Naming_Core.Value()",
                path: "Sources/Naming Core/Naming_Core.swift",
                expectation: .clean
            ),
            .init(
                id: "module selector spelling specification namespace",
                source: "import RFC_6265\nlet cookie: RFC_6265.Cookie? = nil\nlet error = ISO_8824.Error.self",
                path: "Sources/Naming Consumer/Value.swift",
                expectation: .clean
            ),
            .init(
                id: "module selector spelling value member of a same-named type",
                source: "import Census_Schema\nlet migrator = Census_Schema.migrator()",
                path: "Sources/Naming Consumer/Value.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let modules = NamingModuleSelectorImports(viewMode: .sourceAccurate)
            modules.walk(source.tree)
            let visitor = NamingModuleSelectorSpellingVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter,
                modules: modules.names.subtracting(source.types),
                shown: NamingModuleSelectorImports.shown(modules.names, in: source.tree.description)
            )
            visitor.walk(source.tree)
            return visitor.matches
        },
        repair: { source in
            let modules = NamingModuleSelectorImports(viewMode: .sourceAccurate)
            modules.walk(source.tree)
            let visitor = NamingModuleSelectorSpellingVisitor(
                source: source.file,
                severity: .warning,
                converter: source.converter,
                modules: modules.names.subtracting(source.types),
                shown: NamingModuleSelectorImports.shown(modules.names, in: source.tree.description)
            )
            visitor.walk(source.tree)
            let periods = zip(visitor.periods, visitor.periodModules).filter { visitor.shown.contains($0.1) }
            guard !periods.isEmpty else { return .unchanged }
            let text = source.tree.description
            var bytes = Swift::Array(text.utf8)
            for (offset, module) in periods.sorted(by: { $0.0 > $1.0 }) {
                bytes.replaceSubrange(offset..<offset + 1, with: "::\(module).".utf8)
            }
            return .edits([
                .rewrite(path: source.path, contents: Swift::String(decoding: bytes, as: Swift::UTF8.self))
            ])
        }
    )
}

@usableFromInline
internal let namingModuleSelectorSpellingMessage: Swift::String =
    "[module selector spelling] [SOURCE-MODULE-SELECTOR]: qualify a name by an "
    + "imported target module with a module selector, `Module::Name`, not with "
    + "member syntax `Module.Name`. The standard library keeps `Swift.Error`, and "
    + "a namespace type sharing its module's name is reached as `Module::Module.Name`. `rule codes lint --fix` "
    + "rewrites only where the file shows that type; elsewhere the module may declare one, and `Module::Name` "
    + "would not compile."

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
