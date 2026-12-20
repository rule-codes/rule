public import Lint
internal import Linter_Rule_Scope
public import Rule
internal import SwiftSyntax

extension Lint.Rule {
    public static let `append loop without reserve` = Lint.Rule.`append loop without reserve`(in: nil)

    public static func `append loop without reserve`(
        in repository: Rule::Rule.Repository.Coordinate?
    ) -> Lint.Rule {
        .allocation(
            id: "append loop without reserve",
            in: repository,
            controls: { root in
                [
                    .init(
                        id: "append loop without reserve for",
                        source: "func f(_ xs: [Int]) -> [Int] { var out: [Int] = []; for x in xs { out.append(x * 2) }; return out }",
                        path: "\(root)/Sources/Kernel/Double.swift",
                        expectation: .findings(1)
                    ),
                    .init(
                        id: "append loop without reserve initializer",
                        source: "func f(_ n: Int) -> [Int] { var out = [Int](); var i = 0; while i < n { out.append(i); i += 1 }; return out }",
                        path: "\(root)/Sources/Kernel/Range.swift",
                        expectation: .findings(1)
                    ),
                    .init(
                        id: "append loop without reserve reserved",
                        source: "func f(_ xs: [Int]) -> [Int] { var out: [Int] = []; out.reserveCapacity(xs.count); for x in xs { out.append(x) }; return out }",
                        path: "\(root)/Sources/Kernel/Reserved.swift",
                        expectation: .clean
                    ),
                    .init(
                        id: "append loop without reserve outside a loop",
                        source: "func f(_ x: Int) -> [Int] { var out: [Int] = []; out.append(x); return out }",
                        path: "\(root)/Sources/Kernel/Single.swift",
                        expectation: .clean
                    ),
                ]
            },
            message: allocationAppendLoopMessage,
            positions: allocationAppendLoops
        )
    }
}

@usableFromInline
internal let allocationAppendLoopMessage: Swift::String =
    "[append loop without reserve] [rule-codes/Issues#106]: an array that grows by `append` in a loop "
    + "is allocated again each time it outgrows its capacity. Where the final count is known before the "
    + "loop, call `reserveCapacity` first, or build the array with `init(unsafeUninitializedCapacity:)` "
    + "or a fixed-size value."

private func allocationAppendLoops(_ tree: SourceFileSyntax) -> [AbsolutePosition] {
    var positions: [AbsolutePosition] = []
    for list in Lint.Syntax.collect(CodeBlockItemListSyntax.self, in: tree) {
        let items = Swift::Array(list)
        let arrays = Swift::Set(items.compactMap { $0.item.as(VariableDeclSyntax.self).flatMap(allocationEmptyArrayVariable) })
        for (offset, item) in items.enumerated() {
            guard let declaration = item.item.as(VariableDeclSyntax.self),
                let name = allocationEmptyArrayVariable(declaration)
            else { continue }
            var appendsInLoop = false
            var reserves = false
            for later in items[(offset + 1)...] {
                for call in Lint.Syntax.collect(FunctionCallExprSyntax.self, in: later) {
                    guard let base = allocationAppendBase(call), base.name == name else { continue }
                    switch base.method {
                    case "append":
                        if let loop = allocationInnermostLoop(of: Syntax(call)),
                            allocationCounts(Syntax(call), of: name, in: loop, arrays: arrays)
                        {
                            appendsInLoop = true
                        }

                    case "reserveCapacity":
                        reserves = true

                    default:
                        break
                    }
                }
            }
            if appendsInLoop, !reserves {
                positions.append(declaration.positionAfterSkippingLeadingTrivia)
            }
        }
    }
    return positions
}

private func allocationEmptyArrayVariable(_ declaration: VariableDeclSyntax) -> Swift::String? {
    guard declaration.bindingSpecifier.tokenKind == .keyword(.var),
        declaration.bindings.count == 1,
        let binding = declaration.bindings.first,
        let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
        let value = binding.initializer?.value
    else { return nil }
    if let literal = value.as(ArrayExprSyntax.self), literal.elements.isEmpty {
        return binding.typeAnnotation?.type.is(ArrayTypeSyntax.self) == true ? name : nil
    }
    if let call = value.as(FunctionCallExprSyntax.self), call.arguments.isEmpty, call.trailingClosure == nil,
        allocationNamesArrayType(call.calledExpression)
    {
        return name
    }
    return nil
}

private func allocationCounts(
    _ append: Syntax,
    of name: Swift::String,
    in loop: AllocationLoop,
    arrays: Swift::Set<Swift::String>
) -> Swift::Bool {
    if loop.isPackLoop { return false }
    let others = Swift::Set(
        Lint.Syntax.collect(FunctionCallExprSyntax.self, in: loop.body).compactMap { call in
            allocationAppendBase(call).flatMap { $0.method == "append" ? $0.name : nil }
        }
    )
    if !others.subtracting([name]).isDisjoint(with: arrays) { return false }
    var current = append
    while let parent = current.parent, parent.id != loop.body.statements.id {
        if parent.is(IfExprSyntax.self) || parent.is(GuardStmtSyntax.self) { return false }
        current = parent
    }
    guard let statement = current.as(CodeBlockItemListSyntax.Element.self) else { return true }
    for earlier in loop.body.statements {
        if earlier.id == statement.id { break }
        if earlier.item.is(GuardStmtSyntax.self) { return false }
    }
    return true
}

private struct AllocationLoop {
    let body: CodeBlockSyntax
    let isPackLoop: Swift::Bool
}

private func allocationInnermostLoop(of node: Syntax) -> AllocationLoop? {
    var current = node.parent
    while let candidate = current {
        if candidate.is(ClosureExprSyntax.self) || candidate.is(FunctionDeclSyntax.self) { return nil }
        if let loop = candidate.as(ForStmtSyntax.self) {
            return AllocationLoop(body: loop.body, isPackLoop: loop.sequence.is(PackExpansionExprSyntax.self))
        }
        if let loop = candidate.as(WhileStmtSyntax.self) { return AllocationLoop(body: loop.body, isPackLoop: false) }
        if let loop = candidate.as(RepeatStmtSyntax.self) { return AllocationLoop(body: loop.body, isPackLoop: false) }
        current = candidate.parent
    }
    return nil
}

private func allocationAppendBase(_ node: FunctionCallExprSyntax) -> (name: Swift::String, method: Swift::String)? {
    guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
        let base = member.base?.as(DeclReferenceExprSyntax.self)
    else { return nil }
    return (base.baseName.text, member.declName.baseName.text)
}
