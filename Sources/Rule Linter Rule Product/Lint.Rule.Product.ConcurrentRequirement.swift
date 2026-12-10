public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `concurrent requirement` = Lint.Rule(
        id: "concurrent requirement",
        default: .warning,
        controls: [
            .init(
                id: "concurrent requirement in a contract",
                source: "@Interface\npublic struct Client: Client.Interface {\n    public protocol Interface {\n"
                    + "        @concurrent func answers() async throws(Failure) -> [Answer]\n    }\n}",
                path: "Sources/Census/Census.Client.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "concurrent requirement in an implementation",
                source: "@Interface\npublic struct Client: Client.Interface {\n    public protocol Interface {\n"
                    + "        func answers() async throws(Failure) -> [Answer]\n    }\n}\n"
                    + "struct Live { @concurrent func answers() async throws(Failure) -> [Answer] { [] } }",
                path: "Sources/Census/Census.Client.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let visitor = ConcurrentRequirementVisitor(viewMode: .sourceAccurate)
            visitor.walk(source.tree)
            return visitor.found.map { found in
                Lint.Scope.record(
                    at: found.node,
                    in: source,
                    severity: severity,
                    identifier: "concurrent requirement",
                    message: "[concurrent requirement] [IS7]: a requirement of an `@Interface` contract states what "
                        + "is asked, not where it runs. `\(found.name)` is `@concurrent`; take the attribute off the "
                        + "requirement, and put it on the implementation that needs it."
                )
            }
        }
    )
}

private final class ConcurrentRequirementVisitor: SyntaxVisitor {
    var found: [(node: Syntax, name: Swift::String)] = []

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        let contract = node.attributes.contains {
            $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "Interface"
        }
        guard contract else { return .visitChildren }
        for member in node.memberBlock.members {
            guard let requirements = member.decl.as(ProtocolDeclSyntax.self) else { continue }
            for requirement in requirements.memberBlock.members {
                guard let function = requirement.decl.as(FunctionDeclSyntax.self),
                    let attribute = function.attributes.first(where: {
                        $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "concurrent"
                    })
                else { continue }
                found.append((Syntax(attribute), function.name.text))
            }
        }
        return .visitChildren
    }
}
