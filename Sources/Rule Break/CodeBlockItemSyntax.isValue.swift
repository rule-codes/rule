#if Command
    internal import Rule
    internal import SwiftSyntax

    extension CodeBlockItemSyntax {
        var isValue: Swift.Bool {
            guard let list = parent?.as(CodeBlockItemListSyntax.self), list.count == 1, let holder = list.parent else { return false }
            if holder.is(ClosureExprSyntax.self) { return true }
            if holder.is(AccessorBlockSyntax.self) { return true }
            if holder.is(SwitchCaseSyntax.self) { return Self.isValue(branch: holder.parent?.parent) }
            guard let block = holder.as(CodeBlockSyntax.self), let owner = block.parent else { return false }
            if owner.is(IfExprSyntax.self) { return Self.isValue(branch: owner) }
            if case .value? = Rule.Break.Owner(declared: owner) { return true }
            return false
        }

        private static func isValue(branch: Syntax?) -> Swift.Bool {
            var current = branch?.parent
            while let node = current, node.is(IfExprSyntax.self) || node.is(ExpressionStmtSyntax.self) { current = node.parent }
            return current?.as(Self.self)?.isValue ?? true
        }
    }
#endif
