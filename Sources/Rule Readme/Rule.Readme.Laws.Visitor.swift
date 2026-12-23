#if Command
    internal import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Readme.Laws {
        final class Visitor: SyntaxVisitor {
            var functions: [Function] = []
            var scope: [Swift.String] = []

            init() {
                super.init(viewMode: .sourceAccurate)
            }

            override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
                scope.append(node.extendedType.trimmedDescription)
                return .visitChildren
            }

            override func visitPost(_ node: ExtensionDeclSyntax) {
                scope.removeLast()
            }

            override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
                scope.append(node.name.text)
                return .visitChildren
            }

            override func visitPost(_ node: EnumDeclSyntax) { scope.removeLast() }

            override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
                scope.append(node.name.text)
                return .visitChildren
            }

            override func visitPost(_ node: StructDeclSyntax) { scope.removeLast() }

            override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
                let isPublic = node.modifiers.contains { $0.name.tokenKind == .keyword(.public) }
                let isStatic = node.modifiers.contains { $0.name.tokenKind == .keyword(.static) }
                let result = node.signature.returnClause?.type.trimmedDescription ?? ""
                let inLaws = scope.last.map { $0 == "Laws" || $0.hasSuffix(".Laws") } ?? false
                let violations = result.contains("Violation")
                let boolean = isStatic && inLaws && (result == "Bool" || result == "Swift.Bool")
                if isPublic, violations || boolean {
                    let labels = node.signature.parameterClause.parameters.map { "\($0.firstName.text):" }.joined()
                    let name = (scope + ["\(node.name.text)(\(labels))"]).joined(separator: ".")
                    functions.append(Function(name: name))
                }
                return .visitChildren
            }
        }
    }
#endif
