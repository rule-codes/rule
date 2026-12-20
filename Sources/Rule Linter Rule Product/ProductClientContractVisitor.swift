internal import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

internal enum ProductClientContractVisitor {
}

extension ProductClientContractVisitor {
    static func findings(in tree: some SyntaxProtocol) -> [(position: AbsolutePosition, message: Swift::String)] {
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
    ) -> [(position: AbsolutePosition, message: Swift::String)] {
        var findings: [(position: AbsolutePosition, message: Swift::String)] = []
        let name = function.name.text
        for parameter in function.signature.parameterClause.parameters {
            let label = (parameter.secondName ?? parameter.firstName).text
            let type = parameter.type.trimmedDescription
            if productPrincipalNames.contains(label.lowercased()) || productNamesPrincipal(type) {
                findings.append(
                    (
                        parameter.positionAfterSkippingLeadingTrivia,
                        "`\(contract).\(name)` takes the principal `\(label): \(type)`; the answerer knows who asks, "
                            + "from the session on the server and from the device's owner locally."
                    )
                )
            } else if let reason = productCoderless(parameter.type) {
                findings.append(
                    (parameter.positionAfterSkippingLeadingTrivia, "`\(contract).\(name)` takes \(reason) (`\(label)`).")
                )
            }
        }
        if let output = function.signature.returnClause?.type, let reason = productCoderless(output) {
            findings.append((output.positionAfterSkippingLeadingTrivia, "`\(contract).\(name)` gives \(reason)."))
        }
        if let effects = function.signature.effectSpecifiers, let throwsClause = effects.throwsClause {
            let thrown = throwsClause.type?.trimmedDescription
            if thrown == nil || thrown == "any Error" || thrown == "Error" || thrown == "Swift.Error" {
                findings.append(
                    (
                        throwsClause.positionAfterSkippingLeadingTrivia,
                        "`\(contract).\(name)` throws `any Error`; throw the contract's own typed failure."
                    )
                )
            }
        }
        return findings
    }
}
