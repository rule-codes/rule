#if Command
    internal import Rule
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension `Contract Home` {
        internal struct Places {
            let contracts: [Swift::String: Swift::String]
            let vendors: [Swift::String: Swift::String]
        }
    }

    extension `Contract Home`.Places {
        init(graph: Manifest.Graph, target: Manifest.Graph.Target) {
            var owners: [Swift::String: Swift::String] = [:]
            for dependency in graph.dependencies {
                if let organization = dependency.owner { owners[dependency.identity] = organization }
            }
            var contracts: [Swift::String: Swift::String] = [:]
            var vendors: [Swift::String: Swift::String] = [:]
            for edge in target.edges {
                guard case .product(let module, let package) = edge.reference else { continue }
                let identity = package.lowercased()
                let names = Self.names(module: module, package: identity)
                switch owners[identity] {
                case Rule.organization?: for name in names { contracts[name] = identity }
                case Rule.interfaces?: for name in names { vendors[name] = identity }
                default: break
                }
            }
            self.contracts = contracts
            self.vendors = vendors
        }

        private static func names(module: Swift::String, package: Swift::String) -> [Swift::String] {
            let words = module.split(separator: " ").map(Swift::String.init)
            let concept = package.split(separator: "-").joined()
            return Array(Swift::Set([module, words.joined(), words.first ?? module, concept].map { $0.lowercased() }))
        }

        func answers(in node: ExtensionDeclSyntax) -> [`Contract Home`.Answer] {
            let type = node.extendedType.trimmedDescription
            let path = type.split(separator: ".")
            guard path.count > 1, let root = path.first.map({ $0.lowercased() }),
                let contract = contracts[root], vendors[root] == nil
            else { return [] }
            return node.memberBlock.members.compactMap { member in
                guard isFactory(member.decl, of: type), let vendor = vendor(mentionedIn: member.decl) else { return nil }
                return `Contract Home`.Answer(
                    position: member.decl.positionAfterSkippingLeadingTrivia,
                    type: type,
                    contract: contract,
                    vendor: vendor
                )
            }
        }

        private func isFactory(_ declaration: DeclSyntax, of type: Swift::String) -> Swift::Bool {
            if declaration.is(InitializerDeclSyntax.self) { return true }
            guard let function = declaration.as(FunctionDeclSyntax.self),
                function.modifiers.contains(where: { $0.name.text == "static" || $0.name.text == "class" }),
                let result = function.signature.returnClause?.type.trimmedDescription
            else { return false }
            return result == "Self" || result == type
        }

        private func vendor(mentionedIn declaration: DeclSyntax) -> Swift::String? {
            for token in declaration.tokens(viewMode: .sourceAccurate) {
                if let package = vendors[token.text.lowercased()], case .identifier = token.tokenKind { return package }
            }
            return nil
        }
    }
#endif
