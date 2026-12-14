import Lint
internal import Linter_Rule_Scope
internal import Rule_Linter_Rule_Manifest
internal import SwiftParser
internal import SwiftSyntax

internal final class ProductContractVisitor: SyntaxVisitor {
    struct Operation {
        let name: Swift::String
        let position: AbsolutePosition
    }

    struct Contract {
        let name: Swift::String
        let operations: [Operation]
    }

    var contracts: [Contract] = []

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        let interface = node.attributes.contains { element in
            element.as(AttributeSyntax.self)?.attributeName.trimmedDescription.split(separator: ".").last == "Interface"
        }
        let name = node.name.text
        guard interface, !name.hasSuffix("Store") else { return .visitChildren }
        var operations: [Operation] = []
        for member in node.memberBlock.members {
            guard let requirements = member.decl.as(ProtocolDeclSyntax.self), requirements.name.text == "Interface"
            else { continue }
            for requirement in requirements.memberBlock.members {
                guard let function = requirement.decl.as(FunctionDeclSyntax.self) else { continue }
                let output = function.signature.returnClause?.type.trimmedDescription
                    .split(separator: ".").last.map(Swift::String.init)
                guard output != name, output != "Self" else { continue }
                operations.append(Operation(name: function.name.text, position: function.name.positionAfterSkippingLeadingTrivia))
            }
        }
        contracts.append(Contract(name: name, operations: operations))
        return .visitChildren
    }
}
