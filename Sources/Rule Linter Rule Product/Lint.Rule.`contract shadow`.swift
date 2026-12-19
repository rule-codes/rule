public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `contract shadow` = Lint.Rule(
        id: "contract shadow",
        default: .warning,
        controls: [
            .init(
                id: "contract shadow route enum and client struct",
                source: "@Interface\npublic struct Client: Client.Interface {\n    public protocol Interface {\n"
                    + "        func answers(question: Question.ID) async throws(Failure) -> [Answer]\n"
                    + "        func publish(survey: Survey.ID) async throws(Failure)\n    }\n}\n"
                    + "enum Route { case answers(Question.ID), publish(Survey.ID) }\n"
                    + "struct LiveClient {\n    var answers: (Question.ID) async throws -> [Answer]\n"
                    + "    var publish: (Survey.ID) async throws -> Void\n}",
                path: "Sources/Census/Census.Client.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "contract shadow the contract alone",
                source: "@Interface\npublic struct Client: Client.Interface {\n    public protocol Interface {\n"
                    + "        func answers(question: Question.ID) async throws(Failure) -> [Answer]\n"
                    + "        func publish(survey: Survey.ID) async throws(Failure)\n    }\n}\n"
                    + "enum Tab { case answers, surveys }",
                path: "Sources/Census/Census.Client.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            var contracts: [Swift::String: Swift::Set<Swift::String>] = [:]
            for (name, requirements) in source.index.requirements where name.hasSuffix(".Interface") {
                let operations = Swift::Set(requirements.map { Swift::String($0.prefix { $0 != "(" }) })
                if operations.count >= 2 { contracts[Swift::String(name.dropLast(".Interface".count))] = operations }
            }
            let local = ContractShadowContracts(viewMode: .sourceAccurate)
            local.walk(source.tree)
            for (name, operations) in local.contracts where operations.count >= 2 { contracts[name] = operations }
            guard !contracts.isEmpty else { return [] }
            let visitor = ContractShadowVisitor(contracts: contracts)
            visitor.walk(source.tree)
            return visitor.found.map { found in
                Lint.Scope.record(
                    at: found.node,
                    in: source,
                    severity: severity,
                    identifier: "contract shadow",
                    message: "[contract shadow] [C1]: an `@Interface` contract gives its calls as data (`Call`) and "
                        + "its client as the struct itself; nothing names its operations again by hand. `\(found.name)` "
                        + "repeats the operations of `\(found.contract)`; use `\(found.contract).Call` or "
                        + "`\(found.contract)` itself."
                )
            }
        }
    )
}

private final class ContractShadowContracts: SyntaxVisitor {
    var contracts: [Swift::String: Swift::Set<Swift::String>] = [:]

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        guard node.attributes.contains(where: { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "Interface" })
        else { return .visitChildren }
        var operations: Swift::Set<Swift::String> = []
        for member in node.memberBlock.members {
            guard let requirements = member.decl.as(ProtocolDeclSyntax.self) else { continue }
            for requirement in requirements.memberBlock.members {
                if let function = requirement.decl.as(FunctionDeclSyntax.self) { operations.insert(function.name.text) }
            }
        }
        contracts[node.name.text] = operations
        return .visitChildren
    }
}

private final class ContractShadowVisitor: SyntaxVisitor {
    let contracts: [Swift::String: Swift::Set<Swift::String>]
    var found: [(node: Syntax, name: Swift::String, contract: Swift::String)] = []

    init(contracts: [Swift::String: Swift::Set<Swift::String>]) {
        self.contracts = contracts
        super.init(viewMode: .sourceAccurate)
    }

    private func shadowed(_ names: Swift::Set<Swift::String>) -> Swift::String? {
        contracts.sorted { $0.key < $1.key }.first { $0.value.isSubset(of: names) }?.key
    }

    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
        let cases = Swift::Set(
            node.memberBlock.members.compactMap { $0.decl.as(EnumCaseDeclSyntax.self) }.flatMap { $0.elements.map(\.name.text) }
        )
        if let contract = shadowed(cases) { found.append((Syntax(node.name), node.name.text, contract)) }
        return .visitChildren
    }

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        guard !node.attributes.contains(where: { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "Interface" })
        else { return .visitChildren }
        var closures: Swift::Set<Swift::String> = []
        for member in node.memberBlock.members {
            guard let variable = member.decl.as(VariableDeclSyntax.self) else { continue }
            for binding in variable.bindings {
                guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                    let type = binding.typeAnnotation?.type,
                    type.is(FunctionTypeSyntax.self) || type.is(AttributedTypeSyntax.self)
                else { continue }
                closures.insert(name)
            }
        }
        if let contract = shadowed(closures) { found.append((Syntax(node.name), node.name.text, contract)) }
        return .visitChildren
    }
}
