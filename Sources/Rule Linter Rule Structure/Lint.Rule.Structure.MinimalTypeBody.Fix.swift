#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal func structureMinimalTypeBodyFixed(
        _ source: borrowing Lint.Source.Parsed
    ) -> Swift::String? {
        let rewriter = StructureMinimalTypeBodyRewriter(index: source.index)
        let rewritten = rewriter.visit(source.tree)
        guard rewriter.changed else { return nil }
        var statements = rewritten.statements
        for extensionDecl in rewriter.pendingExtensions {
            statements.append(CodeBlockItemSyntax(item: .decl(DeclSyntax(extensionDecl))))
        }
        return rewritten.with(\.statements, statements).description
    }

    internal func structureMinimalTypeBodyIsFileCondition(_ block: IfConfigDeclSyntax) -> Swift::Bool {
        guard block.clauses.count == 1, let clause = block.clauses.first, clause.condition != nil,
            case .statements? = clause.elements
        else { return false }
        let container = block.parent?.parent?.parent
        if container?.is(SourceFileSyntax.self) == true { return true }
        guard container?.is(IfConfigClauseSyntax.self) == true,
            let outer = container?.parent?.parent?.as(IfConfigDeclSyntax.self)
        else { return false }
        return structureMinimalTypeBodyIsFileCondition(outer)
    }

    internal func structureMinimalTypeBodyIsFixEligible(_ node: Syntax) -> Swift::Bool {
        var current = node.parent
        while let ancestor = current {
            if ancestor.is(SourceFileSyntax.self) {
                return true
            }
            if ancestor.is(ExtensionDeclSyntax.self) {
                current = ancestor.parent
                continue
            }
            if let block = ancestor.as(IfConfigDeclSyntax.self), structureMinimalTypeBodyIsFileCondition(block) {
                return true
            }
            if Lint.Syntax.Scope.opens(ancestor) || ancestor.is(IfConfigDeclSyntax.self) { return false }
            current = ancestor.parent
        }
        return false
    }

    internal func structureMinimalTypeBodyAvailability(
        _ attributes: AttributeListSyntax
    ) -> [AttributeListSyntax.Element] {
        attributes.compactMap { element -> AttributeListSyntax.Element? in
            guard let attribute = element.as(AttributeSyntax.self),
                attribute.attributeName.trimmedDescription == "available"
            else { return nil }
            return .attribute(attribute.with(\.leadingTrivia, []).with(\.trailingTrivia, .newline))
        }
    }

    internal func structureMinimalTypeBodyAvailability(
        of node: Syntax,
        own: AttributeListSyntax
    ) -> [AttributeListSyntax.Element]? {
        var outer: AttributeListSyntax?
        var current = node.parent
        while let ancestor = current {
            if let ext = ancestor.as(ExtensionDeclSyntax.self) {
                outer = ext.attributes
                break
            }
            current = ancestor.parent
        }
        for attributes in [outer, own] {
            guard let attributes else { continue }
            if attributes.contains(where: { $0.is(IfConfigDeclSyntax.self) }) { return nil }
        }
        return (outer.map(structureMinimalTypeBodyAvailability) ?? []) + structureMinimalTypeBodyAvailability(own)
    }

    internal func structureMinimalTypeBodyEnclosingExtendedType(_ node: Syntax) -> TypeSyntax? {
        var current = node.parent
        while let ancestor = current {
            if let ext = ancestor.as(ExtensionDeclSyntax.self) {
                return ext.extendedType
            }
            if ancestor.is(SourceFileSyntax.self) { return nil }
            current = ancestor.parent
        }
        return nil
    }

    internal func structureMinimalTypeBodyExtendedType(
        for node: Syntax,
        ownName: TokenSyntax
    ) -> TypeSyntax {
        let bareName = ownName.with(\.leadingTrivia, []).with(\.trailingTrivia, [])
        guard let enclosing = structureMinimalTypeBodyEnclosingExtendedType(node) else {
            return TypeSyntax(IdentifierTypeSyntax(name: bareName))
        }
        let base = enclosing.with(\.leadingTrivia, []).with(\.trailingTrivia, [])
        return TypeSyntax(MemberTypeSyntax(baseType: base, name: bareName))
    }

    internal func structureMinimalTypeBodyMayMoveNestedTypeWhole(
        _ attributes: AttributeListSyntax,
        _ memberBlock: MemberBlockSyntax
    ) -> Swift::Bool {
        !structureMinimalTypeBodyHasExtensionPatternAttribute(attributes)
    }

    internal func structureMinimalTypeBodyPartition(
        _ block: MemberBlockSyntax,
        index: Lint.Source.Index
    ) -> (remaining: MemberBlockItemListSyntax, moved: [MemberBlockItemSyntax])? {
        var remaining: [MemberBlockItemSyntax] = []
        var moved: [MemberBlockItemSyntax] = []

        for member in block.members {
            let decl = member.decl
            if structureMinimalTypeBodyIsTracked(member) {
                remaining.append(member)
                continue
            }
            if let modifiers = decl.asProtocol((any WithModifiersSyntax).self)?.modifiers,
                modifiers.contains(where: { $0.name.tokenKind == .keyword(.override) })
            {
                remaining.append(member)
                continue
            }
            if structureMinimalTypeBodyCannotLeave(decl, in: block, index: index) {
                remaining.append(member)
                continue
            }
            if let variable = decl.as(VariableDeclSyntax.self) {
                if structureMinimalTypeBodyIsPropertyWrapperRequirement(variable, in: block)
                    || structureMinimalTypeBodyIsAppSceneBody(variable, in: block)
                    || structureMinimalTypeBodyHasInitAccessor(variable)
                {
                    remaining.append(member)
                } else if structureMinimalTypeBodyIsStaticOrClassMember(variable.modifiers)
                    || structureMinimalTypeBodyIsComputedProperty(variable)
                {
                    moved.append(member)
                } else {
                    remaining.append(member)
                }
                continue
            }
            if decl.is(FunctionDeclSyntax.self) || decl.is(SubscriptDeclSyntax.self) {
                moved.append(member)
                continue
            }
            if let typealiasDecl = decl.as(TypeAliasDeclSyntax.self) {
                if structureIsProtocolSentinelName(typealiasDecl.name.text) {
                    remaining.append(member)
                } else {
                    moved.append(member)
                }
                continue
            }
            if let nested = Lint.Scope.Declaration.nominal(decl) {
                if structureMinimalTypeBodyMayMoveNestedTypeWhole(nested.attributes, nested.memberBlock) {
                    moved.append(member)
                } else {
                    remaining.append(member)
                }
                continue
            }
            if decl.is(ProtocolDeclSyntax.self) {
                moved.append(member)
                continue
            }
            remaining.append(member)
        }

        guard !moved.isEmpty else { return nil }
        return (MemberBlockItemListSyntax(remaining), moved)
    }

    internal func structureMinimalTypeBodySuppressionWhereClause(
        _ generics: GenericParameterClauseSyntax?,
        _ whereClause: GenericWhereClauseSyntax?
    ) -> GenericWhereClauseSyntax? {
        guard let generics else { return nil }
        var requirements: [GenericRequirementSyntax] = []
        for parameter in generics.parameters {
            let name = parameter.name.text
            let declared = parameter.inheritedType.map { $0.trimmedDescription } ?? ""
            var inWhere = ""
            if let whereClause {
                for requirement in whereClause.requirements {
                    if case .conformanceRequirement(let conformance) = requirement.requirement,
                        conformance.leftType.trimmedDescription == name
                    {
                        inWhere += " " + conformance.rightType.trimmedDescription
                    }
                }
            }
            let suppressed = ["Copyable", "Escapable"].filter { declared.contains("~" + $0) || inWhere.contains("~" + $0) }
            guard !suppressed.isEmpty else { continue }
            let types = suppressed.map {
                TypeSyntax(SuppressedTypeSyntax(withoutTilde: .prefixOperator("~"), type: IdentifierTypeSyntax(name: .identifier($0))))
            }
            let right: TypeSyntax =
                if types.count == 1 {
                    types[0]
                } else {
                    TypeSyntax(
                        CompositionTypeSyntax(
                            elements: CompositionTypeElementListSyntax(
                                types.enumerated().map { index, type in
                                    let last = index == types.indices.last
                                    return CompositionTypeElementSyntax(
                                        type: type.with(\.trailingTrivia, last ? [] : .space),
                                        ampersand: last ? nil : .binaryOperator("&", trailingTrivia: .space)
                                    )
                                }
                            )
                        )
                    )
                }
            requirements.append(
                GenericRequirementSyntax(
                    requirement: .conformanceRequirement(
                        ConformanceRequirementSyntax(
                            leftType: IdentifierTypeSyntax(name: .identifier(name)),
                            colon: .colonToken(trailingTrivia: .space),
                            rightType: right
                        )
                    )
                )
            )
        }
        guard !requirements.isEmpty else { return nil }
        let list = requirements.enumerated().map { index, requirement in
            requirement.with(\.trailingComma, index == requirements.indices.last ? nil : .commaToken(trailingTrivia: .space))
        }
        return GenericWhereClauseSyntax(
            leadingTrivia: .space,
            whereKeyword: .keyword(.where, trailingTrivia: .space),
            requirements: GenericRequirementListSyntax(list)
        )
    }

    internal func structureMinimalTypeBodyNamesOutsideType(
        _ moved: [MemberBlockItemSyntax],
        ownName: Swift::String,
        block: MemberBlockSyntax,
        generics: GenericParameterClauseSyntax?
    ) -> Swift::Bool {
        var allowed: Swift::Set<Swift::String> = [ownName, "Self"]
        for parameter in generics?.parameters ?? [] { allowed.insert(parameter.name.text) }
        for member in block.members {
            let decl = member.decl
            if let d = Lint.Scope.Declaration.type(decl) { allowed.insert(d.name.text) }
            if let d = decl.as(TypeAliasDeclSyntax.self) { allowed.insert(d.name.text) }
        }
        var names: Swift::Set<Swift::String> = []
        for member in moved {
            Lint.Syntax.walk(in: member) { node in
                if let type = node.as(IdentifierTypeSyntax.self) {
                    names.insert(type.name.text)
                } else if let reference = node.as(DeclReferenceExprSyntax.self),
                    reference.parent?.as(MemberAccessExprSyntax.self)?.declName.id != reference.id
                {
                    names.insert(reference.baseName.text)
                }
                return .visitChildren
            }
        }
        for name in names {
            let bare = Swift::String(name.filter { $0 != "`" })
            guard let first = bare.first, first.isUppercase else { continue }
            if !allowed.contains(name) && !allowed.contains(bare) { return true }
        }
        return false
    }

    private func structureMinimalTypeBodyExtension(
        availability: [AttributeListSyntax.Element] = [],
        extendedType: TypeSyntax,
        whereClause: GenericWhereClauseSyntax? = nil,
        members: [MemberBlockItemSyntax]
    ) -> ExtensionDeclSyntax {
        ExtensionDeclSyntax(
            leadingTrivia: .newlines(2),
            attributes: AttributeListSyntax(availability),
            extensionKeyword: .keyword(.extension, trailingTrivia: .space),
            extendedType: extendedType,
            genericWhereClause: whereClause,
            memberBlock: MemberBlockSyntax(
                leftBrace: .leftBraceToken(leadingTrivia: .space),
                members: MemberBlockItemListSyntax(members)
            )
        )
    }

    internal final class StructureMinimalTypeBodyRewriter: SyntaxRewriter {
        var changed: Swift::Bool = false
        var pendingExtensions: [ExtensionDeclSyntax] = []
        let index: Lint.Source.Index

        init(index: Lint.Source.Index = .init()) {
            self.index = index
            super.init()
        }

        override func visit(_ node: IfConfigDeclSyntax) -> DeclSyntax {
            guard structureMinimalTypeBodyIsFileCondition(node) else { return super.visit(node) }
            let outer = pendingExtensions
            pendingExtensions = []
            let visited = super.visit(node)
            let made = pendingExtensions
            pendingExtensions = outer
            guard !made.isEmpty, var block = visited.as(IfConfigDeclSyntax.self), var clause = block.clauses.first,
                case .statements(var statements)? = clause.elements
            else {
                pendingExtensions += made
                return visited
            }
            for extensionDecl in made {
                statements.append(CodeBlockItemSyntax(item: .decl(DeclSyntax(extensionDecl))))
            }
            clause.elements = .statements(statements)
            block.clauses = IfConfigClauseListSyntax([clause])
            return DeclSyntax(block)
        }

        override func visit(_ node: StructDeclSyntax) -> DeclSyntax {
            guard !structureMinimalTypeBodyIsLocal(Syntax(node)) else { return super.visit(node) }
            guard
                let rewritten = fixed(
                    node: node,
                    name: node.name,
                    attributes: node.attributes,
                    generics: node.genericParameterClause,
                    whereClause: node.genericWhereClause,
                    block: node.memberBlock
                )
            else { return super.visit(node) }
            changed = true
            return super.visit(node.with(\.memberBlock, rewritten))
        }

        override func visit(_ node: EnumDeclSyntax) -> DeclSyntax {
            guard !structureMinimalTypeBodyIsLocal(Syntax(node)) else { return super.visit(node) }
            guard
                let rewritten = fixed(
                    node: node,
                    name: node.name,
                    attributes: node.attributes,
                    generics: node.genericParameterClause,
                    whereClause: node.genericWhereClause,
                    block: node.memberBlock
                )
            else { return super.visit(node) }
            changed = true
            return super.visit(node.with(\.memberBlock, rewritten))
        }

        override func visit(_ node: ActorDeclSyntax) -> DeclSyntax {
            guard !structureMinimalTypeBodyIsLocal(Syntax(node)) else { return super.visit(node) }
            guard
                let rewritten = fixed(
                    node: node,
                    name: node.name,
                    attributes: node.attributes,
                    generics: node.genericParameterClause,
                    whereClause: node.genericWhereClause,
                    block: node.memberBlock
                )
            else { return super.visit(node) }
            changed = true
            return super.visit(node.with(\.memberBlock, rewritten))
        }

        override func visit(_ node: ClassDeclSyntax) -> DeclSyntax {
            guard !structureMinimalTypeBodyIsLocal(Syntax(node)),
                !structureExtendsVisitorFamily(node.inheritanceClause),
                mayMoveMembers(of: node),
                let rewritten = fixed(
                    node: node,
                    name: node.name,
                    attributes: node.attributes,
                    generics: node.genericParameterClause,
                    whereClause: node.genericWhereClause,
                    block: node.memberBlock
                )
            else { return super.visit(node) }
            changed = true
            return super.visit(node.with(\.memberBlock, rewritten))
        }

        private func mayMoveMembers(of node: ClassDeclSyntax) -> Swift::Bool {
            if node.modifiers.contains(where: { $0.name.tokenKind == .keyword(.final) }) { return true }
            if node.modifiers.contains(where: { $0.name.tokenKind == .keyword(.open) }) { return false }
            let name = Lint.Syntax.Identifier.unescaped(node.name.text)
            return !index.conformances.values.contains { inherited in
                inherited.contains { spelling in
                    let type = spelling.prefix { $0 != "<" }
                    return type == name || type.hasSuffix(".\(name)")
                }
            }
        }

        private func fixed(
            node: some SyntaxProtocol,
            name: TokenSyntax,
            attributes: AttributeListSyntax,
            generics: GenericParameterClauseSyntax?,
            whereClause: GenericWhereClauseSyntax?,
            block: MemberBlockSyntax
        ) -> MemberBlockSyntax? {
            guard structureMinimalTypeBodyIsFixEligible(Syntax(node)) else { return nil }
            guard !structureMinimalTypeBodyHasExtensionPatternAttribute(attributes) else { return nil }
            guard let availability = structureMinimalTypeBodyAvailability(of: Syntax(node), own: attributes) else {
                return nil
            }
            guard let (remaining, moved) = structureMinimalTypeBodyPartition(block, index: index) else { return nil }
            if structureMinimalTypeBodyEnclosingExtendedType(Syntax(node)) != nil,
                structureMinimalTypeBodyNamesOutsideType(moved, ownName: name.text, block: block, generics: generics)
            {
                return nil
            }
            let extendedType = structureMinimalTypeBodyExtendedType(for: Syntax(node), ownName: name)
            pendingExtensions.append(
                structureMinimalTypeBodyExtension(
                    availability: availability,
                    extendedType: extendedType,
                    whereClause: structureMinimalTypeBodySuppressionWhereClause(generics, whereClause),
                    members: moved
                )
            )
            return block.with(\.members, remaining)
        }
    }
#endif
