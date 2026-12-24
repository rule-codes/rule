#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `array of literal count` = Lint.Rule(.`array of literal count`, default: .note) { source in
            allocationSites(in: source, at: allocationLiteralCountArrays)
        }
    }

    private func allocationLiteralCountArrays(_ tree: SourceFileSyntax) -> [AbsolutePosition] {
        Lint.Syntax.collect(
            FunctionCallExprSyntax.self,
            in: tree,
            where: { node in
                guard allocationNamesArrayType(node.calledExpression),
                    node.arguments.count == 2,
                    let repeated = node.arguments.first, repeated.label?.text == "repeating",
                    let counted = node.arguments.last, counted.label?.text == "count",
                    let count = counted.expression.as(IntegerLiteralExprSyntax.self)?.representedLiteralValue,
                    (1...128).contains(count),
                    count * (allocationElementSize(node.calledExpression, repeated: repeated.expression) ?? 1) <= 1_024
                else { return false }
                return allocationIsInFunction(Syntax(node)) && allocationStays(ExprSyntax(node))
            }
        ).map(\.positionAfterSkippingLeadingTrivia)
    }

    private let allocationScalarSizes: [Swift::String: Swift::Int] = [
        "Bool": 1, "Int8": 1, "UInt8": 1, "Int16": 2, "UInt16": 2, "Float16": 2, "Int32": 4, "UInt32": 4, "Float": 4,
        "Int": 8, "UInt": 8, "Int64": 8, "UInt64": 8, "Double": 8, "Int128": 16, "UInt128": 16,
    ]

    private func allocationElementSize(_ type: ExprSyntax, repeated: ExprSyntax) -> Swift::Int? {
        if let element = type.as(ArrayExprSyntax.self)?.elements.first?.expression { return allocationSize(named: element.trimmedDescription) }
        if let element = type.as(GenericSpecializationExprSyntax.self)?.genericArgumentClause.arguments.first {
            return allocationSize(named: element.argument.trimmedDescription)
        }
        return repeated.as(FunctionCallExprSyntax.self).flatMap { allocationSize(named: $0.calledExpression.trimmedDescription) }
    }

    private func allocationSize(named type: Swift::String) -> Swift::Int? {
        let name = type.split(whereSeparator: { $0 == "." || $0 == ":" }).last.map(Swift::String.init) ?? type
        if let size = allocationScalarSizes[name] { return size }
        guard name.hasPrefix("SIMD"), name.hasSuffix(">"), let open = name.firstIndex(of: "<"),
            let lanes = Swift::Int(name[name.index(name.startIndex, offsetBy: 4)..<open]),
            let scalar = allocationScalarSizes[Swift::String(name[name.index(after: open)...].dropLast())]
        else { return nil }
        return (lanes == 3 ? 4 : lanes) * scalar
    }

    private func allocationIsInFunction(_ node: Syntax) -> Swift::Bool {
        var current = node.parent
        while let candidate = current {
            switch candidate.kind {
            case .functionDecl, .initializerDecl, .deinitializerDecl, .subscriptDecl, .accessorBlock: return true
            case .memberBlock, .sourceFile: return false
            default: current = candidate.parent
            }
        }
        return false
    }

    private func allocationStays(_ array: ExprSyntax, through seen: Swift::Set<SyntaxIdentifier> = []) -> Swift::Bool {
        if allocationIsReadInPlace(array) { return true }
        guard let binding = array.parent?.as(InitializerClauseSyntax.self)?.parent?.as(PatternBindingSyntax.self),
            let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
            let scope = allocationScope(of: Syntax(binding))
        else { return false }
        if seen.contains(binding.id) { return true }
        return Lint.Syntax.collect(DeclReferenceExprSyntax.self, in: scope, where: { $0.baseName.text == name })
            .filter { $0.parent?.as(MemberAccessExprSyntax.self)?.declName.id != $0.id }
            .allSatisfy { allocationStays(ExprSyntax($0), through: seen.union([binding.id])) }
    }

    private func allocationScope(of node: Syntax) -> Syntax? {
        var current = node.parent
        while let candidate = current {
            switch candidate.kind {
            case .codeBlock, .closureExpr, .accessorBlock, .switchCase: return candidate
            case .memberBlock, .sourceFile: return nil
            default: current = candidate.parent
            }
        }
        return nil
    }

    private let allocationLendingMembers: Swift::Set<Swift::String> = [
        "count", "indices", "span", "mutableSpan", "withUnsafeBufferPointer", "withUnsafeMutableBufferPointer", "withUnsafeBytes",
        "withUnsafeMutableBytes",
    ]

    private func allocationIsReadInPlace(_ array: ExprSyntax) -> Swift::Bool {
        guard let parent = array.parent else { return false }
        if let element = parent.as(SubscriptCallExprSyntax.self), element.calledExpression.id == array.id {
            guard element.arguments.count == 1, let index = element.arguments.first, index.label == nil else { return false }
            return !allocationIsRange(index.expression)
        }
        if let member = parent.as(MemberAccessExprSyntax.self), member.base?.id == array.id {
            return allocationLendingMembers.contains(member.declName.baseName.text)
        }
        return parent.as(ForStmtSyntax.self)?.sequence.id == array.id
    }

    private func allocationIsRange(_ index: ExprSyntax) -> Swift::Bool {
        let ranges: Swift::Set<Swift::String> = ["..<", "..."]
        return index.tokens(viewMode: .sourceAccurate).contains { ranges.contains($0.text) }
    }
#endif
