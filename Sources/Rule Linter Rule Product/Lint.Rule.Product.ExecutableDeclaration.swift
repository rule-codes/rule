public import Lint
internal import Linter_Rule_Scope
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `executable declaration` = Lint.Rule(
        id: "executable declaration",
        default: .warning,
        controls: [
            .init(
                id: "executable declaration beside the entry point",
                source: "import Census\n@main struct Main { static func main() async { await serve(Census.routes) } }\n"
                    + "struct Routes {}\nfunc serve(_ routes: Routes) async {}\nextension Census.Page { var path: String { \"\" } }",
                path: "Hosts/census/Main.swift",
                expectation: .findings(3)
            ),
            .init(
                id: "executable declaration the entry point alone",
                source: "import Census\nlet server = Census.Server()\nawait server.run()",
                path: "Hosts/census/main.swift",
                expectation: .clean
            ),
            .init(
                id: "executable declaration a library target",
                source: "struct Routes {}",
                path: "Sources/Census/Routes.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard let target = executableTarget(source) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let found = source.tree.statements.compactMap { item -> (position: AbsolutePosition, name: Swift::String)? in
                guard let declaration = item.item.as(DeclSyntax.self) else { return nil }
                if declaration.is(ImportDeclSyntax.self) || declaration.is(VariableDeclSyntax.self)
                    || declaration.is(IfConfigDeclSyntax.self)
                {
                    return nil
                }
                if let attributes = declaration.asProtocol((any WithAttributesSyntax).self)?.attributes,
                    attributes.contains(where: { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "main" })
                {
                    return nil
                }
                let name =
                    declaration.asProtocol((any NamedDeclSyntax).self)?.name.text
                    ?? declaration.as(ExtensionDeclSyntax.self).map { "extension " + $0.extendedType.trimmedDescription }
                    ?? "\(declaration.kind)"
                return (declaration.positionAfterSkippingLeadingTrivia, name)
            }
            return Lint.Rule.Observation(
                findings: found.map { found in
                    Lint.Scope.record(
                        at: found.position,
                        in: source,
                        severity: severity,
                        identifier: "executable declaration",
                        message: "[executable declaration] [R8]: an executable target holds only its entry point, the "
                            + "`@main` type or the top-level code of `main.swift`. `\(found.name)` in `\(target)` "
                            + "belongs in a library target, where tests reach it."
                    )
                },
                coverage: .measured
            )
        }
    )
}

private func executableTarget(_ source: borrowing Lint.Source.Parsed) -> Swift::String? {
    let components = ManifestPackageSources.relative(source).split(separator: "/").map(Swift::String.init)
    if components.dropLast().contains("Hosts") { return "Hosts" }
    guard let anchor = components.dropLast().firstIndex(of: "Sources"), anchor + 2 < components.count,
        let root = Lint.Scope.File.root(of: source)
    else { return nil }
    let folder = ([root] + components[..<anchor]).joined(separator: "/")
    let target = components[anchor + 1]
    guard ManifestPackageSources.graph(root: folder)?.target(named: target)?.kind == .executable else { return nil }
    return target
}
