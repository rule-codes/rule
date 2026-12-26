#if Command
    internal import Rule
    internal import SwiftSyntax

    extension Rule.Break {
        enum Owner {
            case value(TypeSyntax, isBuilt: Swift.Bool)
            case nothing
            case failable
            case hash
            case closure
        }
    }

    extension Rule.Break.Owner {
        init?(of node: some SyntaxProtocol, in uses: Rule.Break.Uses = .init()) {
            var current = node.parent
            while let node = current {
                if node.is(ClosureExprSyntax.self) {
                    self = .closure
                    return
                }
                if let owner = Self(declared: node, in: uses) {
                    self = owner
                    return
                }
                current = node.parent
            }
            return nil
        }

        init?(declared node: Syntax, in uses: Rule.Break.Uses = .init()) {
            if let function = node.as(FunctionDeclSyntax.self) {
                self = Self(function, in: uses)
            } else if let initializer = node.as(InitializerDeclSyntax.self) {
                self = initializer.optionalMark == nil ? .nothing : .failable
            } else if node.is(DeinitializerDeclSyntax.self) {
                self = .nothing
            } else if let accessor = node.as(AccessorDeclSyntax.self) {
                guard accessor.accessorSpecifier.tokenKind == .keyword(.get) else {
                    self = .nothing
                    return
                }
                self.init(property: accessor.parent?.parent?.parent)
            } else if let block = node.as(AccessorBlockSyntax.self), case .getter = block.accessors {
                self.init(property: block.parent)
            } else {
                return nil
            }
        }

        private init(_ function: FunctionDeclSyntax, in uses: Rule.Break.Uses) {
            if Self.isHash(function) {
                self = .hash
            } else if let type = function.signature.returnClause?.type, !["Void", "()", "Swift.Void"].contains(type.trimmedDescription) {
                self = .value(type, isBuilt: Self.isBuilt(function.attributes))
            } else {
                self = Self.takesHasher(function) && uses.isHashing(function.name.text) ? .hash : .nothing
            }
        }

        static func isHash(_ function: FunctionDeclSyntax) -> Swift.Bool {
            function.name.text == "hash" && function.signature.parameterClause.parameters.first?.firstName.text == "into"
        }

        static func takesHasher(_ function: FunctionDeclSyntax) -> Swift.Bool {
            function.signature.parameterClause.parameters.contains { parameter in
                ["inout Hasher", "inout Swift.Hasher", "inout Swift::Hasher"].contains(parameter.type.trimmedDescription)
            }
        }

        private init?(property node: Syntax?) {
            if let binding = node?.as(PatternBindingSyntax.self) {
                guard let type = binding.typeAnnotation?.type else { return nil }
                let attributes = binding.parent?.parent?.as(VariableDeclSyntax.self)?.attributes
                self = .value(type, isBuilt: attributes.map(Self.isBuilt) ?? false)
            } else if let member = node?.as(SubscriptDeclSyntax.self) {
                self = .value(member.returnClause.type, isBuilt: Self.isBuilt(member.attributes))
            } else {
                return nil
            }
        }

        private static func isBuilt(_ attributes: AttributeListSyntax) -> Swift.Bool {
            attributes.contains { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription.first?.isUppercase ?? false }
        }
    }

    extension Rule.Break.Owner {
        func fallback(for expression: ExprSyntax?) -> Swift.String? {
            let given = expression?.trimmedDescription
            if case .failable = self { return given == "nil" ? nil : "nil" }
            guard case .value(let type, isBuilt: false) = self else { return nil }
            let chosen: Swift.String
            if type.is(OptionalTypeSyntax.self) {
                chosen = "nil"
            } else if type.is(ArrayTypeSyntax.self) {
                chosen = "[]"
            } else if type.is(DictionaryTypeSyntax.self) {
                chosen = "[:]"
            } else {
                var name = type.trimmedDescription
                for prefix in ["Swift.", "Swift::"] where name.hasPrefix(prefix) { name.removeFirst(prefix.count) }
                switch name.prefix(while: { $0 != "<" }) {
                case "Bool": chosen = given == "false" ? "true" : "false"

                case "Int", "Int8", "Int16", "Int32", "Int64", "Int128", "UInt", "UInt8", "UInt16", "UInt32", "UInt64", "UInt128", "Double", "Float":
                    chosen = given == "0" ? "1" : "0"

                case "String", "Substring": chosen = "\"\""
                case "Optional": chosen = "nil"
                case "Array", "Set", "ArraySlice", "ContiguousArray": chosen = "[]"
                case "Dictionary": chosen = "[:]"
                default: return nil
                }
            }
            return chosen == given ? nil : chosen
        }
    }
#endif
