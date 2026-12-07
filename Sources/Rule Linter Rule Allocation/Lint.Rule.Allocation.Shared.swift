internal import Lint
internal import Rule_Linter_Rule_Manifest
internal import Rule_Model
internal import SwiftSyntax

/// The allocation rules judge the code of atoms, molecules, standards and compositions, in the `Sources` of a
/// library target. Tools (`control`), tests, benchmarks and macro targets run at build or test time, where an
/// allocation does not matter (Coen, 5 December 2026, on rule-codes/Issues#106; scope recorded on rule-codes/rule#44).
internal let allocationLayers: Swift::Set<Rule_Model::Rule.Layer> = [.atoms, .molecules, .standards, .compositions]

/// The modules only a macro implementation imports.
internal let allocationMacroModules: Swift::Set<Swift::String> = [
    "SwiftSyntaxMacros", "SwiftCompilerPlugin", "SwiftSyntaxMacroExpansion",
]

/// Whether the allocation rules judge `source`, in `repository`.
internal func allocationApplies(
    to source: borrowing Lint.Source.Parsed,
    in repository: Rule_Model::Rule.Repository.Coordinate?
) -> Swift::Bool {
    guard let layer = repository?.layer, allocationLayers.contains(layer),
        let target = manifestSourceTarget(ofPath: source.file.name.path)
    else { return false }
    return !allocationIsMacroTarget(target, source: source)
}

/// A target is a macro target when one of its files imports a module only a macro implementation imports.
private func allocationIsMacroTarget(_ target: Swift::String, source: borrowing Lint.Source.Parsed) -> Swift::Bool {
    let finder = AllocationMacroImportFinder(viewMode: .sourceAccurate)
    finder.walk(source.tree)
    if finder.found { return true }
    let folder = "Sources/\(target)/"
    for (path, imports) in source.index.imports where path.hasPrefix(folder) || path.contains("/\(folder)") {
        if imports.contains(where: { allocationMacroModules.contains($0.module) }) { return true }
    }
    return false
}

/// Finds an import of a macro module anywhere in a file, inside `#if` included.
private final class AllocationMacroImportFinder: SyntaxVisitor {
    var found = false

    override func visit(_ node: ImportDeclSyntax) -> SyntaxVisitorContinueKind {
        if let module = node.path.first?.name.text, allocationMacroModules.contains(module) { found = true }
        return .skipChildren
    }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
}

extension Lint.Rule {
    /// An allocation rule: a note on a source shape that allocates, judged where `allocationApplies` says.
    internal static func allocation(
        id: Lint.Rule.ID,
        in repository: Rule_Model::Rule.Repository.Coordinate?,
        controls: (_ root: Swift::String) -> [Lint.Rule.Control],
        visitor: @escaping @Sendable (Source.File, Diagnostic.Severity, SourceLocationConverter) -> AllocationVisitor
    ) -> Lint.Rule {
        let root = "/workspace/\(repository?.name ?? "swift-package")"
        let scoped: [Lint.Rule.Control]
        if let layer = repository?.layer, allocationLayers.contains(layer) {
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

/// The walker each allocation rule subclasses: it records a finding at a position with the rule's message.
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

/// The call `base` is, when it calls a member named one of `names` (`xs.map { }`, `xs.map(\.a)`), and the member
/// access it calls.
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

/// Whether a call passes a transform: one argument or a trailing closure.
internal func allocationPassesTransform(_ call: FunctionCallExprSyntax) -> Swift::Bool {
    (call.arguments.count == 1 && call.arguments.first?.label == nil && call.trailingClosure == nil)
        || (call.arguments.isEmpty && call.trailingClosure != nil)
}

/// Whether `expression` names `Array`, `Array<T>`, `ContiguousArray` or `[T]` as a type to initialize.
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

/// Whether an element of an array literal reads as a type: `[UInt8]`, `[Byte]`, `[Foo.Bar]`.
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
