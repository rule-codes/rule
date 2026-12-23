#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `contract shadow` = Lint.Rule(.`contract shadow`) { source in
            var contracts: [Swift::String: Swift::Set<Swift::String>] = [:]
            for (name, requirements) in source.index.requirements where name.hasSuffix(".Interface") {
                let operations = Swift::Set(requirements.map { Swift::String($0.prefix { $0 != "(" }) })
                if operations.count >= 2 { contracts[Swift::String(name.dropLast(".Interface".count))] = operations }
            }
            for (name, operations) in contractShadowContracts(in: source.tree) where operations.count >= 2 {
                contracts[name] = operations
            }
            guard !contracts.isEmpty else { return [] }
            return contractShadows(in: source.tree, contracts: contracts).map { found in
                Lint.Rule.Site(
                    found.node,
                    here: "`\(found.name)` repeats the operations of `\(found.contract)`; use `\(found.contract).Call` or "
                        + "`\(found.contract)` itself."
                )
            }
        }
    }

    private func contractShadowIsInterface(_ node: StructDeclSyntax) -> Swift::Bool {
        node.attributes.contains(where: { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "Interface" })
    }

    private func contractShadowContracts(in tree: some SyntaxProtocol) -> [Swift::String: Swift::Set<Swift::String>] {
        var contracts: [Swift::String: Swift::Set<Swift::String>] = [:]
        for node in Lint.Syntax.collect(StructDeclSyntax.self, in: tree, where: contractShadowIsInterface) {
            var operations: Swift::Set<Swift::String> = []
            for member in node.memberBlock.members {
                guard let requirements = member.decl.as(ProtocolDeclSyntax.self) else { continue }
                for requirement in requirements.memberBlock.members {
                    if let function = requirement.decl.as(FunctionDeclSyntax.self) { operations.insert(function.name.text) }
                }
            }
            contracts[node.name.text] = operations
        }
        return contracts
    }

    private func contractShadows(
        in tree: some SyntaxProtocol,
        contracts: [Swift::String: Swift::Set<Swift::String>]
    ) -> [(node: Syntax, name: Swift::String, contract: Swift::String)] {
        func shadowed(_ names: Swift::Set<Swift::String>) -> Swift::String? {
            contracts.sorted { $0.key < $1.key }.first { $0.value.isSubset(of: names) }?.key
        }
        var found: [(node: Syntax, name: Swift::String, contract: Swift::String)] = []
        Lint.Syntax.walk(in: tree) { node in
            if let node = node.as(EnumDeclSyntax.self) {
                let cases = Swift::Set(
                    node.memberBlock.members.compactMap { $0.decl.as(EnumCaseDeclSyntax.self) }
                        .flatMap { $0.elements.map(\.name.text) }
                )
                if let contract = shadowed(cases) { found.append((Syntax(node.name), node.name.text, contract)) }
            } else if let node = node.as(StructDeclSyntax.self), !contractShadowIsInterface(node) {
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
            }
            return .visitChildren
        }
        return found
    }
#endif
