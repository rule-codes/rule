#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Closure {
        internal struct Witness {
            private let index: Lint.Source.Index
            private var requirements: [Swift::String: Set<[Swift::String]>] = [:]
        }
    }

    extension Closure.Witness {
        internal init(in tree: SourceFileSyntax) {
            index = .collect(from: tree)
            Lint.Syntax.walk(in: tree) { node in
                guard let declaration = node.as(ProtocolDeclSyntax.self) else { return .visitChildren }
                let found = declaration.memberBlock.members.compactMap { Self.signature(Syntax($0.decl)) }
                requirements[declaration.name.text, default: []].formUnion(found)
                return .visitChildren
            }
        }

        internal func holds(_ node: Syntax) -> Bool {
            guard let signature = Self.signature(node), let owner = Lint.Source.Index.owner(of: node),
                node.parent?.parent?.parent?.parent?.is(ProtocolDeclSyntax.self) != true
            else { return false }
            let leaf = owner.split(separator: ".").last.map { Swift::String($0) } ?? owner
            return index.protocols(reachableFrom: owner).union([leaf]).contains { name in
                requirements[name]?.contains(signature) == true
            }
        }

        private static func signature(_ node: Syntax) -> [Swift::String]? {
            if let function = node.as(FunctionDeclSyntax.self) {
                let isStatic = function.modifiers.contains { modifier in
                    modifier.name.tokenKind == .keyword(.static) || modifier.name.tokenKind == .keyword(.class)
                }
                return [function.name.text, "\(isStatic)"] + parts(function.signature.parameterClause.parameters)
            }
            guard let initializer = node.as(InitializerDeclSyntax.self) else { return nil }
            return ["init", "false"] + parts(initializer.signature.parameterClause.parameters)
        }

        private static func parts(_ parameters: FunctionParameterListSyntax) -> [Swift::String] {
            parameters.flatMap { parameter in
                let closure = isClosureType(parameter.type) ? bare(parameter.type).tokens(viewMode: .sourceAccurate) : nil
                return [parameter.firstName.text, closure?.map(\.text).joined(separator: " ") ?? ""]
            }
        }

        private static func bare(_ type: TypeSyntax) -> TypeSyntax {
            if let attributed = type.as(AttributedTypeSyntax.self) { return bare(attributed.baseType) }
            if let tuple = type.as(TupleTypeSyntax.self), tuple.elements.count == 1, let only = tuple.elements.first {
                return bare(only.type)
            }
            return type
        }
    }
#endif
