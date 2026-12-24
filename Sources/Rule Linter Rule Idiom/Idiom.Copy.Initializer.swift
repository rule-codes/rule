#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Idiom.Copy {
        struct Initializer {
            let declaration: InitializerDeclSyntax
            let structure: StructDeclSyntax
        }
    }

    extension Idiom.Copy.Initializer {
        init?(_ items: CodeBlockItemListSyntax) {
            guard let body = items.parent?.as(CodeBlockSyntax.self), let declaration = body.parent?.as(InitializerDeclSyntax.self) else { return nil }
            var node = declaration.parent
            while let current = node {
                if let structure = current.as(StructDeclSyntax.self) {
                    self.init(declaration: declaration, structure: structure)
                    return
                }
                if current.isProtocol((any DeclGroupSyntax).self) { return nil }
                node = current.parent
            }
            return nil
        }

        func isWritten(assigning names: [Swift::String]) -> Swift::Bool {
            guard declaration.attributes.isEmpty, declaration.optionalMark == nil, declaration.genericParameterClause == nil,
                declaration.genericWhereClause == nil, declaration.signature.effectSpecifiers == nil
            else { return false }
            let properties = properties(in: structure.memberBlock.members)
            let parameters = Swift::Array(declaration.signature.parameterClause.parameters)
            guard parameters.count == properties.count, Swift::Set(names) == Swift::Set(properties.map(\.name)), names.count == properties.count
            else { return false }
            for (parameter, property) in Swift::zip(parameters, properties) {
                let label = Lint.Syntax.Identifier.unescaped(parameter.firstName.text)
                let name = parameter.secondName.map { Lint.Syntax.Identifier.unescaped($0.text) } ?? label
                guard label == property.name, name == property.name else { return false }
                guard !property.defaults || parameter.defaultValue != nil else { return false }
                if let optional = property.optional, optional != parameter.type.is(OptionalTypeSyntax.self) { return false }
            }
            return access == written(properties)
        }

        private var access: Access { Self.access(declaration.modifiers) ?? .internal }

        private func written(_ properties: [Property]) -> Access {
            let stated = Self.access(structure.modifiers) ?? extended ?? .internal
            return properties.reduce(stated) { Swift::min($0, $1.access) }
        }

        private var extended: Access? {
            var node = structure.parent
            while let current = node {
                if let group = current.as(ExtensionDeclSyntax.self) { return Self.access(group.modifiers) }
                if current.isProtocol((any DeclGroupSyntax).self) { return nil }
                node = current.parent
            }
            return nil
        }

        private func properties(in members: MemberBlockItemListSyntax) -> [Property] {
            var properties: [Property] = []
            for member in members {
                if let conditional = member.decl.as(IfConfigDeclSyntax.self) {
                    if let first = conditional.clauses.first?.elements?.as(MemberBlockItemListSyntax.self) {
                        properties += self.properties(in: first)
                    }
                    continue
                }
                guard let variable = member.decl.as(VariableDeclSyntax.self),
                    !variable.modifiers.contains(where: { ["static", "class", "lazy"].contains($0.name.text) })
                else { continue }
                let mutable = variable.bindingSpecifier.text == "var"
                var type: TypeSyntax?
                var found: [Property] = []
                for binding in variable.bindings.reversed() {
                    type = binding.typeAnnotation?.type ?? type
                    guard Self.isStored(binding), let pattern = binding.pattern.as(IdentifierPatternSyntax.self) else { continue }
                    guard mutable || binding.initializer == nil else { continue }
                    let optional = binding.typeAnnotation?.type.is(OptionalTypeSyntax.self) == true
                    found.append(
                        Property(
                            name: Lint.Syntax.Identifier.unescaped(pattern.identifier.text),
                            optional: type.map { $0.is(OptionalTypeSyntax.self) },
                            defaults: binding.initializer != nil || (mutable && optional && variable.attributes.isEmpty),
                            access: Self.access(variable.modifiers, setter: true) ?? Self.access(variable.modifiers) ?? .internal
                        )
                    )
                }
                properties += found.reversed()
            }
            return properties
        }

        private static func isStored(_ binding: PatternBindingSyntax) -> Swift::Bool {
            guard let block = binding.accessorBlock else { return true }
            guard case .accessors(let accessors) = block.accessors else { return false }
            return accessors.allSatisfy { ["willSet", "didSet"].contains($0.accessorSpecifier.text) }
        }

        private static func access(_ modifiers: DeclModifierListSyntax, setter: Swift::Bool = false) -> Access? {
            for modifier in modifiers where (modifier.detail != nil) == setter {
                switch modifier.name.text {
                case "private", "fileprivate": return .fileprivate
                case "internal": return .internal
                case "package": return .package
                case "public", "open": return .public
                default: continue
                }
            }
            return nil
        }
    }
#endif
