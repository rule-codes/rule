#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `minimal type body` = Lint.Rule(
            .`minimal type body`,
            repair: { source in
                guard let contents = structureMinimalTypeBodyFixed(source) else { return .unchanged }
                return .edits([.rewrite(path: source.path, contents: contents)])
            }
        ) { source in
            if source.file.name.id.split(separator: "/", omittingEmptySubsequences: true).dropLast().contains("Tests") {
                return []
            }
            return StructureMinimalTypeBodyVisitor(index: source.index).matches(in: source.tree)
        }
    }

    internal func structureMinimalTypeBodyIsComputedProperty(_ node: VariableDeclSyntax) -> Swift::Bool {
        for binding in node.bindings {
            if let accessors = binding.accessorBlock {
                switch accessors.accessors {
                case .accessors(let accessorList):
                    for accessor in accessorList {
                        switch accessor.accessorSpecifier.tokenKind {
                        case .keyword(.get), .keyword(.set),
                            .keyword(._read), .keyword(._modify):
                            return true

                        default:
                            continue
                        }
                    }

                case .getter:
                    return true
                }
            }
        }
        return false
    }

    internal func structureMinimalTypeBodyIsPropertyWrapperRequirement(
        _ variable: VariableDeclSyntax,
        in block: MemberBlockSyntax
    ) -> Swift::Bool {
        guard !structureMinimalTypeBodyIsStaticOrClassMember(variable.modifiers) else { return false }
        let attributes = block.parent.flatMap { Lint.Scope.Declaration.nominal($0) }?.attributes
        guard let attributes,
            attributes.contains(where: {
                $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "propertyWrapper"
            })
        else { return false }
        return variable.bindings.contains { binding in
            guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else {
                return false
            }
            return name == "wrappedValue" || name == "projectedValue"
        }
    }

    internal func structureMinimalTypeBodyIsAppSceneBody(
        _ variable: VariableDeclSyntax,
        in block: MemberBlockSyntax
    ) -> Swift::Bool {
        guard !structureMinimalTypeBodyIsStaticOrClassMember(variable.modifiers),
            let group = block.parent?.asProtocol((any DeclGroupSyntax).self),
            group.attributes.contains(where: { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "main" }),
            variable.bindings.count == 1,
            let binding = variable.bindings.first,
            binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text == "body",
            let type = binding.typeAnnotation?.type.as(SomeOrAnyTypeSyntax.self),
            type.someOrAnySpecifier.tokenKind == .keyword(.some)
        else { return false }
        let constraint = type.constraint.trimmedDescription
        return constraint == "Scene" || constraint == "SwiftUI.Scene"
    }

    internal func structureMinimalTypeBodyHasInitAccessor(_ variable: VariableDeclSyntax) -> Swift::Bool {
        variable.bindings.contains { binding in
            guard case .accessors(let accessors) = binding.accessorBlock?.accessors else { return false }
            return accessors.contains { $0.accessorSpecifier.tokenKind == .keyword(.`init`) }
        }
    }

    internal func structureMinimalTypeBodyIsStaticOrClassMember(
        _ modifiers: DeclModifierListSyntax
    )
        -> Swift::Bool
    {
        for modifier in modifiers {
            switch modifier.name.tokenKind {
            case .keyword(.static), .keyword(.class):
                return true

            default:
                continue
            }
        }
        return false
    }

    internal func structureMinimalTypeBodyCannotLeave(
        _ decl: DeclSyntax,
        in block: MemberBlockSyntax,
        index: Lint.Source.Index
    ) -> Swift::Bool {
        guard let type = block.parent else { return false }
        let modifiers = decl.asProtocol((any WithModifiersSyntax).self)?.modifiers
        if let typealiasDecl = decl.as(TypeAliasDeclSyntax.self) {
            guard let owner = Lint.Source.Index.owner(of: Syntax(decl)) else { return false }
            return index.isGenericParameter(typealiasDecl.name.text, enclosing: owner)
        }
        if let subscriptDecl = decl.as(SubscriptDeclSyntax.self),
            modifiers?.contains(where: { $0.name.tokenKind == .keyword(.static) }) ?? false,
            let first = subscriptDecl.parameterClause.parameters.first,
            first.secondName != nil, first.firstName.text == "_enclosingInstance",
            Lint.Scope.Declaration.nominal(type)?.attributes.contains(where: {
                $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "propertyWrapper"
            }) ?? false
        {
            return true
        }
        guard type.is(ClassDeclSyntax.self),
            decl.is(FunctionDeclSyntax.self) || decl.is(SubscriptDeclSyntax.self)
                || decl.as(VariableDeclSyntax.self).map(structureMinimalTypeBodyIsComputedProperty) ?? false
        else { return false }
        if modifiers?.contains(where: { $0.name.tokenKind == .keyword(.open) }) ?? false { return true }
        guard let owner = Lint.Source.Index.owner(of: Syntax(decl)) else { return false }
        return index.overrides(decl, of: owner)
    }

    internal struct StructureMinimalTypeBodyVisitor {
        let index: Lint.Source.Index
    }

    internal func structureMinimalTypeBodyIsTracked(_ member: MemberBlockItemSyntax) -> Swift::Bool {
        member.leadingTrivia.contains { piece in
            guard case .lineComment(let text) = piece else { return false }
            guard let marker = text.range(of: "TRACKING:") else { return false }
            let rest = text[marker.upperBound...]
            guard let issue = rest.range(of: "toolchain-issues#") else { return false }
            return rest[issue.upperBound...].first?.isNumber == true
        }
    }

    internal func structureMinimalTypeBodyHasExtensionPatternAttribute(
        _ attributes: AttributeListSyntax
    ) -> Swift::Bool {
        for attribute in attributes {
            guard let attr = attribute.as(AttributeSyntax.self) else { continue }
            let name = attr.attributeName.trimmedDescription
            if name == "resultBuilder" || name.hasSuffix(".resultBuilder") {
                return true
            }
            let leaf = name.split(separator: ".").last.map(Swift::String.init) ?? name
            guard let first = leaf.first, first.isUppercase else { continue }
            if structureMinimalTypeBodyNonMacroCapitalisedAttributes.contains(leaf) { continue }
            return true
        }
        return false
    }

    internal let structureMinimalTypeBodyNonMacroCapitalisedAttributes: Swift::Set<Swift::String> = [
        "MainActor",
        "NSCopying", "NSManaged", "NSApplicationMain",
        "UIApplicationMain",
        "IBOutlet", "IBAction", "IBDesignable", "IBInspectable", "IBSegueAction",
        "GKInspectable",
    ]

    internal func structureMinimalTypeBodyIsLocal(_ node: Syntax) -> Swift::Bool {
        var current = node.parent
        while let candidate = current {
            if candidate.is(CodeBlockSyntax.self) || candidate.is(ClosureExprSyntax.self)
                || candidate.is(AccessorBlockSyntax.self)
            {
                return true
            }
            current = candidate.parent
        }
        return false
    }

    extension StructureMinimalTypeBodyVisitor {

        func matches(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(Syntax.self, in: tree).flatMap { node -> [Lint.Rule.Site] in
                guard let block = checkedBlock(node) else { return [] }
                return checkMembers(block).map { Lint.Rule.Site(at: $0) }
            }
        }

        private func checkedBlock(_ node: Syntax) -> MemberBlockSyntax? {
            guard let group = Lint.Scope.Declaration.nominal(node),
                !structureMinimalTypeBodyIsLocal(node),
                !structureMinimalTypeBodyHasExtensionPatternAttribute(group.attributes)
            else { return nil }
            if let classDecl = node.as(ClassDeclSyntax.self), structureExtendsVisitorFamily(classDecl.inheritanceClause) {
                return nil
            }
            return group.memberBlock
        }

        private func checkMembers(_ block: MemberBlockSyntax) -> [AbsolutePosition] {
            var positions: [AbsolutePosition] = []
            func emit(at position: AbsolutePosition) { positions.append(position) }
            for member in Lint.Syntax.Conditional.members(block) {
                if structureMinimalTypeBodyIsTracked(member) { continue }
                let decl = member.decl
                if let modifiers = decl.asProtocol((any WithModifiersSyntax).self)?.modifiers,
                    modifiers.contains(where: { $0.name.tokenKind == .keyword(.override) })
                {
                    continue
                }
                if structureMinimalTypeBodyCannotLeave(decl, in: block, index: index) { continue }
                if let variable = decl.as(VariableDeclSyntax.self) {
                    if structureMinimalTypeBodyIsPropertyWrapperRequirement(variable, in: block)
                        || structureMinimalTypeBodyIsAppSceneBody(variable, in: block)
                        || structureMinimalTypeBodyHasInitAccessor(variable)
                    {
                        continue
                    }
                    if structureMinimalTypeBodyIsStaticOrClassMember(variable.modifiers) {
                        emit(at: variable.bindingSpecifier.positionAfterSkippingLeadingTrivia)
                    } else if structureMinimalTypeBodyIsComputedProperty(variable) {
                        emit(at: variable.bindingSpecifier.positionAfterSkippingLeadingTrivia)
                    }
                    continue
                }
                if let function = decl.as(FunctionDeclSyntax.self) {
                    emit(at: function.funcKeyword.positionAfterSkippingLeadingTrivia)
                    continue
                }
                if let subscriptDecl = decl.as(SubscriptDeclSyntax.self) {
                    emit(at: subscriptDecl.subscriptKeyword.positionAfterSkippingLeadingTrivia)
                    continue
                }
                if let typealiasDecl = decl.as(TypeAliasDeclSyntax.self) {
                    let aliasName = typealiasDecl.name.text
                    if structureIsProtocolSentinelName(aliasName) {
                        continue
                    }
                    emit(at: typealiasDecl.typealiasKeyword.positionAfterSkippingLeadingTrivia)
                    continue
                }
                if let nested = Lint.Scope.Declaration.nominal(decl) {
                    if !structureMinimalTypeBodyHasExtensionPatternAttribute(nested.attributes) {
                        emit(at: nested.introducer.positionAfterSkippingLeadingTrivia)
                    }
                    continue
                }
                if let nested = decl.as(ProtocolDeclSyntax.self) {
                    emit(at: nested.protocolKeyword.positionAfterSkippingLeadingTrivia)
                    continue
                }
            }
            return positions
        }
    }
#endif
