internal import Lint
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
    let finder = AllocationMacroImportFinder(viewMode: .sourceAccurate)
    finder.walk(source.tree)
    if finder.found { return true }
    let folder = "Sources/\(target)/"
    for (path, imports) in source.index.imports where path.underlying.hasPrefix(folder) || path.underlying.contains("/\(folder)") {
        if imports.contains(where: { allocationMacroModules.contains($0.module) }) { return true }
    }
    return false
}

private final class AllocationMacroImportFinder: SyntaxVisitor {
    var found = false

    override func visit(_ node: ImportDeclSyntax) -> SyntaxVisitorContinueKind {
        if let module = node.path.first?.name.text, allocationMacroModules.contains(module) { found = true }
        return .skipChildren
    }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
}

extension Lint.Rule {
    internal static func allocation(
        id: Lint.Rule.ID,
        in repository: Rule::Rule.Repository.Coordinate?,
        controls: (_ root: Swift::String) -> [Lint.Rule.Control],
        visitor: @escaping @Sendable (Source.File, Diagnostic.Severity, SourceLocationConverter) -> AllocationVisitor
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
                let walker = visitor(source.file, severity, source.converter)
                walker.walk(source.tree)
                return Lint.Rule.Observation(findings: walker.matches, coverage: .measured)
            }
        )
    }
}

internal class AllocationVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    let identifier: Swift::String
    let message: Swift::String
    var matches: [Diagnostic.Record] = []

    init(
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        identifier: Swift::String,
        message: Swift::String
    ) {
        self.source = source
        self.severity = severity
        self.converter = converter
        self.identifier = identifier
        self.message = message
        super.init(viewMode: .sourceAccurate)
    }

    func record(at position: AbsolutePosition) {
        let location = converter.location(for: position)
        matches.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: identifier,
                message: message
            )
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
