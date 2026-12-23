#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum ProductClientContractVisitor {
    }

    extension ProductClientContractVisitor {
        static func findings(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            let structs = Lint.Syntax.collect(
                StructDeclSyntax.self,
                in: tree,
                where: { node in
                    let interface = node.attributes.contains { element in
                        element.as(AttributeSyntax.self)?.attributeName.trimmedDescription.split(separator: ".").last
                            == "Interface"
                    }
                    return interface && node.name.text.hasSuffix("Client")
                }
            )
            return structs.flatMap { node in
                node.memberBlock.members.compactMap { $0.decl.as(ProtocolDeclSyntax.self) }.flatMap { protocolDecl in
                    protocolDecl.memberBlock.members.compactMap { $0.decl.as(FunctionDeclSyntax.self) }.flatMap { function in
                        check(function, contract: node.name.text)
                    }
                }
            }
        }

        private static func check(
            _ function: FunctionDeclSyntax,
            contract: Swift::String
        ) -> [Lint.Rule.Site] {
            var findings: [Lint.Rule.Site] = []
            let name = function.name.text
            for parameter in function.signature.parameterClause.parameters {
                let label = (parameter.secondName ?? parameter.firstName).text
                let type = parameter.type.trimmedDescription
                if productPrincipalNames.contains(label.lowercased()) || productNamesPrincipal(type) {
                    let values = ["contract": contract, "name": name, "label": label, "type": type]
                    findings.append(Lint.Rule.Site(parameter, case: "principal parameter", values))
                } else if let reason = productCoderless(parameter.type) {
                    let values = ["contract": contract, "name": name, "reason": reason, "label": label]
                    findings.append(Lint.Rule.Site(parameter, case: "coderless parameter", values))
                }
            }
            if let output = function.signature.returnClause?.type, let reason = productCoderless(output) {
                let values = ["contract": contract, "name": name, "reason": reason]
                findings.append(Lint.Rule.Site(output, case: "coderless result", values))
            }
            if let effects = function.signature.effectSpecifiers, let throwsClause = effects.throwsClause {
                let thrown = throwsClause.type?.trimmedDescription
                if thrown == nil || thrown == "any Error" || thrown == "Error" || thrown == "Swift.Error" {
                    findings.append(Lint.Rule.Site(throwsClause, case: "untyped throws", ["contract": contract, "name": name]))
                }
            }
            return findings
        }
    }
#endif
