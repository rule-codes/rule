#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `fatal error outside tests` = Lint.Rule(.`fatal error outside tests`, suppression: .next) { source in
            let path = source.file.name.id
            guard path.hasPrefix("Sources/") || path.contains("/Sources/") else {
                return []
            }
            if path.split(separator: "/").contains(where: { $0.hasSuffix("Test Support") }) {
                return []
            }
            return Lint.Syntax.collect(FunctionCallExprSyntax.self, in: source.tree, where: idiomIsReportedFatalError)
                .map { Lint.Rule.Site($0) }
        }
    }

    private func idiomIsReportedFatalError(_ node: FunctionCallExprSyntax) -> Swift::Bool {
        let isFatalError: Swift::Bool =
            if let reference = node.calledExpression.as(DeclReferenceExprSyntax.self) {
                reference.baseName.text == "fatalError"
            } else if let member = node.calledExpression.as(MemberAccessExprSyntax.self) {
                member.declName.baseName.text == "fatalError"
                    && member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == "Swift"
            } else {
                false
            }
        return isFatalError && !idiomIsSoleStatementOfNeverBody(node) && !idiomIsInsideUnavailableDecl(Syntax(node))
    }

    private func idiomIsInsideUnavailableDecl(_ node: Syntax) -> Swift::Bool {
        var current = node.parent
        while let candidate = current {
            if let attributes = candidate.asProtocol((any WithAttributesSyntax).self)?.attributes {
                for element in attributes {
                    guard case .attribute(let attribute) = element,
                        attribute.attributeName.trimmedDescription == "available",
                        let arguments = attribute.arguments
                    else { continue }
                    if arguments.tokens(viewMode: .sourceAccurate).contains(where: {
                        $0.tokenKind == .keyword(.unavailable) || $0.text == "unavailable"
                    }) {
                        return true
                    }
                }
            }
            current = candidate.parent
        }
        return false
    }

    private func idiomIsSoleStatementOfNeverBody(_ node: FunctionCallExprSyntax) -> Swift::Bool {
        let statement: Syntax =
            if let returned = node.parent?.as(ReturnStmtSyntax.self) {
                Syntax(returned)
            } else {
                Syntax(node)
            }
        guard let item = statement.parent?.as(CodeBlockItemSyntax.self),
            let items = item.parent?.as(CodeBlockItemListSyntax.self),
            items.count == 1,
            let container = items.parent
        else { return false }
        if let block = container.as(AccessorBlockSyntax.self) {
            return idiomIsNeverTyped(block)
        }
        guard let body = container.as(CodeBlockSyntax.self) else { return false }
        if let function = body.parent?.as(FunctionDeclSyntax.self) {
            return function.signature.returnClause.map { idiomIsNever($0.type) } ?? false
        }
        guard let accessor = body.parent?.as(AccessorDeclSyntax.self),
            accessor.accessorSpecifier.tokenKind == .keyword(.get),
            let block = accessor.parent?.as(AccessorDeclListSyntax.self)?.parent?.as(AccessorBlockSyntax.self)
        else { return false }
        return idiomIsNeverTyped(block)
    }

    internal func idiomIsNeverTyped(_ block: AccessorBlockSyntax) -> Swift::Bool {
        if let binding = block.parent?.as(PatternBindingSyntax.self) {
            return binding.typeAnnotation.map { idiomIsNever($0.type) } ?? false
        }
        if let subscriptDecl = block.parent?.as(SubscriptDeclSyntax.self) {
            return idiomIsNever(subscriptDecl.returnClause.type)
        }
        return false
    }

    internal func idiomIsNever(_ type: TypeSyntax) -> Swift::Bool {
        if let identifier = type.as(IdentifierTypeSyntax.self) {
            identifier.name.text == "Never"
                && (identifier.moduleSelector.map { $0.moduleName.text == "Swift" } ?? true)
        } else if let member = type.as(MemberTypeSyntax.self) {
            member.name.text == "Never"
                && member.baseType.as(IdentifierTypeSyntax.self)?.name.text == "Swift"
        } else {
            false
        }
    }
#endif
