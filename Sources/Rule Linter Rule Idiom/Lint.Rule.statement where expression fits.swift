#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `statement where expression fits` = Lint.Rule(.`statement where expression fits`) { source in
            Lint.Syntax.collect(ExpressionStmtSyntax.self, in: source.tree).compactMap { node in
                guard let chain = node.expression.as(IfExprSyntax.self), idiomBranchesShareShape(chain) else {
                    return nil
                }
                return Lint.Rule.Site(chain)
            }
        }
    }

    private func idiomBranchesShareShape(_ chain: IfExprSyntax) -> Swift::Bool {
        guard let branches = idiomBranches(of: chain), let first = branches.first, first != nil else { return false }
        return branches.allSatisfy { $0 == first }
    }

    private func idiomBranches(of node: IfExprSyntax) -> [Swift::String?]? {
        let head = idiomShape(of: node.body)
        return switch node.elseBody {
        case .none: nil
        case .codeBlock(let block)?: [head, idiomShape(of: block)]
        case .ifExpr(let next)?: idiomBranches(of: next).map { [head] + $0 }
        }
    }

    private func idiomShape(of block: CodeBlockSyntax) -> Swift::String? {
        guard block.statements.count == 1, let item = block.statements.first?.item else {
            return nil
        }
        if let statement = item.as(ReturnStmtSyntax.self) {
            return statement.expression == nil ? nil : "return"
        }
        let expression = item.as(ExpressionStmtSyntax.self)?.expression ?? item.as(ExprSyntax.self)
        guard let sequence = expression?.as(SequenceExprSyntax.self),
            sequence.elements.count == 3
        else {
            return nil
        }
        let elements = Swift::Array(sequence.elements)
        guard elements[1].is(AssignmentExprSyntax.self),
            let target = elements[0].as(DeclReferenceExprSyntax.self)
        else {
            return nil
        }
        return "assign " + target.baseName.text
    }
#endif
