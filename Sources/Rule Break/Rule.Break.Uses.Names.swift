#if Command
    internal import Rule
    internal import SwiftSyntax

    extension Rule.Break.Uses {
        final class Names: SyntaxVisitor {
            var functions: [FunctionDeclSyntax] = []
            var count: [Swift.String: Swift.Int] = [:]

            init() { super.init(viewMode: .sourceAccurate) }

            static func asides(in node: Syntax) -> [Swift.String: [Swift.Bool]] {
                let names = Rule.Break.Uses.Names()
                names.walk(node)
                var asides: [Swift.String: [Swift.Bool]] = [:]
                for function in names.functions where names.count[function.name.text] == 1 && Rule.Break.Declaration.isPrivate(function) {
                    let parameters = function.signature.parameterClause.parameters
                    guard let body = function.body, parameters.allSatisfy({ $0.defaultValue == nil && $0.ellipsis == nil }) else { continue }
                    let visitor = Rule.Break.Uses.Visitor()
                    visitor.walk(body)
                    let taken = parameters.map { visitor.uses.isAside(($0.secondName ?? $0.firstName).text) }
                    if taken.contains(true) { asides[function.name.text] = taken }
                }
                return asides
            }

            override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
                functions.append(node)
                count[node.name.text, default: 0] += 1
                return .visitChildren
            }

            override func visit(_ node: PatternBindingSyntax) -> SyntaxVisitorContinueKind {
                let isFunction = node.typeAnnotation?.type.trimmedDescription.contains("->") == true
                if isFunction || node.initializer?.value.is(ClosureExprSyntax.self) == true { count[node.pattern.trimmedDescription, default: 0] += 1 }
                return .visitChildren
            }

            override func visit(_ node: FunctionParameterSyntax) -> SyntaxVisitorContinueKind {
                if node.type.trimmedDescription.contains("->") { count[(node.secondName ?? node.firstName).text, default: 0] += 1 }
                return .visitChildren
            }
        }
    }
#endif
