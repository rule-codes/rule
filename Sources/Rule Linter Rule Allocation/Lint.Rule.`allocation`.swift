internal import Lint
internal import Linter_Rule_Scope
internal import Rule
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

internal let allocationKinds: Swift::Set<Rule::Rule.Kind> = [.atom, .standard, .composition, .extensions]

internal let allocationMacroModules: Swift::Set<Swift::String> = [
    "SwiftSyntaxMacros", "SwiftCompilerPlugin", "SwiftSyntaxMacroExpansion",
]

internal func allocationApplies(
    to source: borrowing Lint.Source.Parsed,
    in repository: Rule::Rule.Repository.Coordinate?
) -> Swift::Bool {
    guard let kind = repository?.kind, allocationKinds.contains(kind),
        let target = Manifest.target(ofPath: source.file.name.path)
    else { return false }
    return !allocationIsMacroTarget(target, source: source)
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
    for (path, imports) in source.index.imports where path.underlying.hasPrefix(folder) || path.underlying.contains("/\(folder)") {
        if imports.contains(where: { allocationMacroModules.contains($0.module) }) { return true }
    }
    return false
}

extension Lint.Rule {
    internal static func allocation(
        id: Lint.Rule.ID,
        in repository: Rule::Rule.Repository.Coordinate?,
        controls: (_ root: Swift::String) -> [Lint.Rule.Control],
        message: Swift::String,
        positions: @escaping @Sendable (SourceFileSyntax) -> [AbsolutePosition]
    ) -> Lint.Rule {
        let root = "/workspace/\(repository?.name ?? "swift-package")"
        let scoped: [Lint.Rule.Control]
        if let kind = repository?.kind, allocationKinds.contains(kind) {
            scoped =
                controls(root) + [
                    .init(
                        id: .init(stringLiteral: "\(id.underlying) test target"),
                        source: "func f(_ xs: [Int]) -> Int { xs.map { $0 }.count }",
                        path: "\(root)/Tests/Kernel Tests/Fixture.swift",
                        expectation: .clean,
                        applicability: .inapplicable
                    ),
                    .init(
                        id: .init(stringLiteral: "\(id.underlying) macro target"),
                        source: "#if Syntax\nimport SwiftSyntaxMacros\n#endif\nfunc f(_ xs: [Int]) -> Int { xs.map { $0 }.count }",
                        path: "\(root)/Sources/Kernel Macro Plugin/Derive.swift",
                        expectation: .clean,
                        applicability: .inapplicable
                    ),
                ]
        } else {
            scoped = [
                .init(
                    id: .init(stringLiteral: "\(id.underlying) outside the library layers"),
                    source: "func f(_ xs: [Int]) -> Int { xs.map { $0 }.count }",
                    path: "\(root)/Sources/Kernel/Kernel.swift",
                    expectation: .clean,
                    applicability: .inapplicable
                )
            ]
        }
        return Lint.Rule(
            id: id,
            default: .note,
            controls: scoped,
            observe: { source, severity in
                guard allocationApplies(to: source, in: repository) else {
                    return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
                }
                let findings = positions(source.tree).map { position in
                    source.record(at: position, severity: severity, identifier: id.underlying, message: message)
                }
                return Lint.Rule.Observation(findings: findings, coverage: .measured)
            }
        )
    }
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
