#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `grdb import` = Lint.Rule(.`grdb import`) { source in
            GRDBImportVisitor.sites(in: source.tree, manifest: Lint.Rule.Scope.File.isManifest(source.path)).map { Site($0) }
        }
    }

    internal enum GRDBImportVisitor {
    }

    extension GRDBImportVisitor {
        static func sites(in tree: some SyntaxProtocol, manifest: Swift::Bool) -> [Syntax] {
            var sites: [Syntax] = []
            Lint.Syntax.walk(in: tree) { node in
                if let declaration = node.as(ImportDeclSyntax.self) {
                    if declaration.path.first?.name.text == "GRDB" { sites.append(node) }
                    return .skipChildren
                }
                if let literal = node.as(StringLiteralExprSyntax.self) {
                    guard manifest else { return .skipChildren }
                    let text = Lint.SQL.Statement.text(of: literal)
                    if text == "GRDB.swift" || text.hasSuffix("/GRDB.swift") || text.hasSuffix("/GRDB.swift.git") {
                        sites.append(node)
                    }
                    return .skipChildren
                }
                return .visitChildren
            }
            return sites
        }
    }
#endif
