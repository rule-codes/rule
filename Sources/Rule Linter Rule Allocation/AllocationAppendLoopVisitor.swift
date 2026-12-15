public import Lint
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
            visitor: { AllocationAppendLoopVisitor(source: $0, severity: $1, converter: $2) }
        )
    }
}

@usableFromInline
internal let allocationAppendLoopMessage: Swift::String =
    "[append loop without reserve] [rule-codes/Issues#106]: an array that grows by `append` in a loop "
    + "is allocated again each time it outgrows its capacity. Where the final count is known before the "
    + "loop, call `reserveCapacity` first, or build the array with `init(unsafeUninitializedCapacity:)` "
    + "or a fixed-size value."

private final class AllocationAppendLoopVisitor: AllocationVisitor {
    init(source: Source.File, severity: Diagnostic.Severity, converter: SourceLocationConverter) {
        super.init(
            source: source,
            severity: severity,
            converter: converter,
            identifier: "append loop without reserve",
            message: allocationAppendLoopMessage
        )
    }

    override func visit(_ node: CodeBlockItemListSyntax) -> SyntaxVisitorContinueKind {
        let items = Swift::Array(node)
        let arrays = Swift::Set(items.compactMap { $0.item.as(VariableDeclSyntax.self).flatMap(allocationEmptyArrayVariable) })
        for (offset, item) in items.enumerated() {
            guard let declaration = item.item.as(VariableDeclSyntax.self),
                let name = allocationEmptyArrayVariable(declaration)
            else { continue }
            let uses = AllocationArrayUseFinder(name: name, arrays: arrays)
            for later in items[(offset + 1)...] {
                uses.walk(later)
            }
            if uses.appendsInLoop, !uses.reserves {
                record(at: declaration.positionAfterSkippingLeadingTrivia)
            }
        }
        return .visitChildren
    }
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

private final class AllocationArrayUseFinder: SyntaxVisitor {
    let name: Swift::String
    let arrays: Swift::Set<Swift::String>
    var appendsInLoop = false
    var reserves = false

    init(name: Swift::String, arrays: Swift::Set<Swift::String>) {
        self.name = name
        self.arrays = arrays
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard let base = allocationAppendBase(node), base.name == name else { return .visitChildren }
        switch base.method {
        case "append":
            if let loop = allocationInnermostLoop(of: Syntax(node)), counts(Syntax(node), in: loop) {
                appendsInLoop = true
            }

        case "reserveCapacity":
            reserves = true

        default:
            break
        }
        return .visitChildren
    }

    private func counts(_ append: Syntax, in loop: AllocationLoop) -> Swift::Bool {
        if loop.isPackLoop { return false }
        let others = AllocationAppendNames()
        others.walk(loop.body)
        if !others.names.subtracting([name]).isDisjoint(with: arrays) { return false }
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

private final class AllocationAppendNames: SyntaxVisitor {
    var names: Swift::Set<Swift::String> = []

    init() { super.init(viewMode: .sourceAccurate) }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        if let base = allocationAppendBase(node), base.method == "append" { names.insert(base.name) }
        return .visitChildren
    }
}
