#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `isolation assumption` = Lint.Rule(.`isolation assumption`, suppression: .next) { source in
            guard concurrencyIsSourceFile(source.address) else { return [] }
            var findings: [(position: AbsolutePosition, isImport: Swift::Bool)] = []
            Lint.Syntax.walk(in: source.tree) { node in
                if let node = node.as(ImportDeclSyntax.self) {
                    let preconcurrency = node.attributes.contains { element in
                        element.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "preconcurrency"
                    }
                    if preconcurrency { findings.append((node.positionAfterSkippingLeadingTrivia, true)) }
                    return .skipChildren
                }
                if let node = node.as(FunctionCallExprSyntax.self) {
                    let name =
                        node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
                        ?? node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text
                    if name == "assumeIsolated" { findings.append((node.positionAfterSkippingLeadingTrivia, false)) }
                }
                return .visitChildren
            }
            return findings.map { finding in
                Lint.Rule.Site(at: finding.position, case: finding.isImport ? "preconcurrency import" : "assume isolated")
            }
        }
    }
#endif
