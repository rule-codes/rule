#if Command
    internal import Rule_Definitions
    internal import Path
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    internal let allocationMacroModules: Swift::Set<Swift::String> = [
        "SwiftSyntaxMacros", "SwiftCompilerPlugin", "SwiftSyntaxMacroExpansion",
    ]

    internal func allocationSites(
        in source: borrowing Lint.Source.Parsed,
        at positions: (SourceFileSyntax) -> [AbsolutePosition]
    ) -> [Lint.Rule.Site]? {
        guard let target = Manifest.target(ofPath: source.address), !allocationIsMacroTarget(target, source: source) else { return nil }
        return positions(source.tree).map { Lint.Rule.Site(at: $0) }
    }

    private func allocationIsMacroTarget(_ target: Swift::String, source: borrowing Lint.Source.Parsed) -> Swift::Bool {
        let imported = Lint.Syntax.contains(
            ImportDeclSyntax.self,
            in: source.tree,
            skipping: { $0.is(FunctionDeclSyntax.self) },
            where: { $0.path.first.map { allocationMacroModules.contains($0.name.text) } ?? false }
        )
        if imported { return true }
        let folder = "Sources/\(target)/"
        for (path, imports) in source.index.imports where path.portable.hasPrefix(folder) || path.portable.contains("/\(folder)") {
            if imports.contains(where: { allocationMacroModules.contains($0.module) }) { return true }
        }
        return false
    }

    internal func allocationCall(
        _ base: ExprSyntax?,
        named names: Swift::Set<Swift::String>
    ) -> (call: FunctionCallExprSyntax, member: MemberAccessExprSyntax)? {
        guard let call = base?.as(FunctionCallExprSyntax.self),
            let member = call.calledExpression.as(MemberAccessExprSyntax.self),
            names.contains(member.declName.baseName.text)
        else { return nil }
        return (call, member)
    }

    internal func allocationPassesTransform(_ call: FunctionCallExprSyntax) -> Swift::Bool {
        (call.arguments.count == 1 && call.arguments.first?.label == nil && call.trailingClosure == nil)
            || (call.arguments.isEmpty && call.trailingClosure != nil)
    }

    internal func allocationNamesArrayType(_ expression: ExprSyntax) -> Swift::Bool {
        if let reference = expression.as(DeclReferenceExprSyntax.self) {
            return reference.baseName.text == "Array" || reference.baseName.text == "ContiguousArray"
        }
        if let specialized = expression.as(GenericSpecializationExprSyntax.self) {
            return allocationNamesArrayType(specialized.expression)
        }
        if let literal = expression.as(ArrayExprSyntax.self) {
            return literal.elements.count == 1 && literal.elements.first.map { allocationIsTypeLike($0.expression) } ?? false
        }
        if let member = expression.as(MemberAccessExprSyntax.self) {
            return member.declName.baseName.text == "Array" && member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == "Swift"
        }
        return false
    }

    private func allocationIsTypeLike(_ expression: ExprSyntax) -> Swift::Bool {
        if expression.is(TypeExprSyntax.self) { return true }
        if let reference = expression.as(DeclReferenceExprSyntax.self) {
            return reference.baseName.text.first?.isUppercase ?? false
        }
        if let member = expression.as(MemberAccessExprSyntax.self) {
            return member.declName.baseName.text.first?.isUppercase ?? false
        }
        if let specialized = expression.as(GenericSpecializationExprSyntax.self) {
            return allocationIsTypeLike(specialized.expression)
        }
        return false
    }
#endif
