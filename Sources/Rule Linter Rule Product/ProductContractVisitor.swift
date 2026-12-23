#if Command
    import Lint
    import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftParser
    internal import SwiftSyntax

    internal enum ProductContractVisitor {
        struct Operation {
            let name: Swift::String
            let position: AbsolutePosition
        }

        struct Contract {
            let name: Swift::String
            let operations: [Operation]
        }

        static func contracts(in tree: some SyntaxProtocol) -> [Contract] {
            Lint.Syntax.collect(StructDeclSyntax.self, in: tree).compactMap(contract)
        }

        private static func contract(_ node: StructDeclSyntax) -> Contract? {
            let interface = node.attributes.contains { element in
                element.as(AttributeSyntax.self)?.attributeName.trimmedDescription.split(separator: ".").last == "Interface"
            }
            let name = node.name.text
            guard interface, !name.hasSuffix("Store") else { return nil }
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
            return Contract(name: name, operations: operations)
        }
    }
#endif
