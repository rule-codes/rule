public import Lint
public import Rule_Model
internal import SwiftSyntax

extension Lint.Rule {
    public static let `append loop without reserve` = Lint.Rule.`append loop without reserve`(in: nil)

    public static func `append loop without reserve`(
        in repository: Rule_Model::Rule.Repository.Coordinate?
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

internal final class AllocationAppendLoopVisitor: AllocationVisitor {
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
        for (offset, item) in items.enumerated() {
            guard let declaration = item.item.as(VariableDeclSyntax.self),
                let name = allocationEmptyArrayVariable(declaration)
            else { continue }
            let uses = AllocationArrayUseFinder(name: name)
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

/// The name a `var` declares when it starts as an empty array: `var a: [T] = []`, `var a = [T]()`,
/// `var a: [T] = [T]()`, `var a = Array<T>()`.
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

/// Whether the statements after a declaration append to the array inside a loop, and whether they reserve its
/// capacity anywhere.
private final class AllocationArrayUseFinder: SyntaxVisitor {
    let name: Swift::String
    var loops = 0
    var appendsInLoop = false
    var reserves = false

    init(name: Swift::String) {
        self.name = name
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: ForStmtSyntax) -> SyntaxVisitorContinueKind {
        loops += 1
        return .visitChildren
    }
    override func visitPost(_ node: ForStmtSyntax) { loops -= 1 }
    override func visit(_ node: WhileStmtSyntax) -> SyntaxVisitorContinueKind {
        loops += 1
        return .visitChildren
    }
    override func visitPost(_ node: WhileStmtSyntax) { loops -= 1 }
    override func visit(_ node: RepeatStmtSyntax) -> SyntaxVisitorContinueKind {
        loops += 1
        return .visitChildren
    }
    override func visitPost(_ node: RepeatStmtSyntax) { loops -= 1 }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
            member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == name
        else { return .visitChildren }
        switch member.declName.baseName.text {
        case "append":
            if loops > 0 { appendsInLoop = true }

        case "reserveCapacity":
            reserves = true

        default:
            break
        }
        return .visitChildren
    }
}
