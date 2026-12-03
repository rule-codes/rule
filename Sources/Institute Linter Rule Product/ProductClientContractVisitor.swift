internal import SwiftSyntax

/// Finds what may not cross a client contract in the protocol nested in each `@Interface` struct named for a client.
internal final class ProductClientContractVisitor: SyntaxVisitor {
    var findings: [(position: AbsolutePosition, message: Swift::String)] = []

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        let interface = node.attributes.contains { element in
            element.as(AttributeSyntax.self)?.attributeName.trimmedDescription.split(separator: ".").last == "Interface"
        }
        guard interface, node.name.text.hasSuffix("Client") else { return .visitChildren }
        for member in node.memberBlock.members {
            guard let protocolDecl = member.decl.as(ProtocolDeclSyntax.self) else { continue }
            for requirement in protocolDecl.memberBlock.members {
                guard let function = requirement.decl.as(FunctionDeclSyntax.self) else { continue }
                check(function, contract: node.name.text)
            }
        }
        return .visitChildren
    }

    private func check(_ function: FunctionDeclSyntax, contract: Swift::String) {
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
    }
}
