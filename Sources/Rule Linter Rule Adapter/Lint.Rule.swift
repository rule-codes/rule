#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {

        public static let `framework import` = Lint.Rule(.`framework import`) { source in
            Lint.Syntax.collect(ImportDeclSyntax.self, in: source.tree).compactMap { node -> Lint.Rule.Site? in
                guard let module = node.path.first?.name.text,
                    !Lint.Framework.admits(module, at: source.path)
                else { return nil }
                return Lint.Rule.Site(node, case: "outside its adapter", ["module": module])
            }
        }
    }

    extension Lint.Rule {

        public static let `owned api` = Lint.Rule(.`owned api`) { source in
            guard !Lint.Scope.Target.isTest(source.path) else { return [] }
            let target = Lint.Scope.Target.name(of: source.path)
            var sites: [Lint.Rule.Site] = []
            Lint.Syntax.walk(in: source.tree) { node in
                let name: Swift::String?
                if let ref = node.as(DeclReferenceExprSyntax.self) {
                    let text = ref.baseName.text
                    name = (text != "contentsOf" && Lint.Framework.API.owners[text] != nil) ? text : nil
                } else if let ident = node.as(IdentifierTypeSyntax.self) {
                    let text = ident.name.text
                    name = (text != "contentsOf" && Lint.Framework.API.owners[text] != nil) ? text : nil
                } else if let call = node.as(FunctionCallExprSyntax.self) {
                    let labels = call.arguments.compactMap { $0.label?.text }
                    name =
                        if labels.contains("resolvingBookmarkData") {
                            "resolvingBookmarkData"
                        } else if labels.isEmpty, call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == "Process" {
                            "Process()"
                        } else if labels.first == "contentsOf", ownedAPICallee(call) == "Data" {
                            "contentsOf"
                        } else {
                            nil
                        }
                } else {
                    name = nil
                }
                if let name, !Lint.Framework.API.owns(target, name) {
                    sites.append(ownedAPISite(node, name: name))
                }
                return .visitChildren
            }
            return sites
        }
    }

    private func ownedAPISite(_ node: Syntax, name: Swift::String) -> Lint.Rule.Site {
        let owner = Lint.Framework.API.owners[name] ?? ""
        guard !owner.isEmpty else {
            let replacement = Lint.Framework.API.replacements[name] ?? "swift-file-system"
            return Lint.Rule.Site(node, case: "no owner", ["name": name, "replacement": replacement])
        }
        return Lint.Rule.Site(node, case: "outside its owner", ["name": name, "owner": owner])
    }

    private func ownedAPICallee(_ node: FunctionCallExprSyntax) -> Swift::String? {
        if let reference = node.calledExpression.as(DeclReferenceExprSyntax.self) { return reference.baseName.text }
        if let member = node.calledExpression.as(MemberAccessExprSyntax.self), member.declName.baseName.text == "init",
            let base = member.base?.as(DeclReferenceExprSyntax.self)
        {
            return base.baseName.text
        }
        return nil
    }
#endif
