internal import Byte
internal import Lint
internal import Package_Manager_Model
internal import SwiftSyntax

internal final class ManifestBareStringDependencyVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    var matches: [Diagnostic.Record] = []
    var unhandledSourceShape: Swift::String?

    private var fileScopeBindings: [Swift::String: ExprSyntax] = [:]
    private var dependencyAccessorBodies: [Swift::String: ExprSyntax] = [:]

    init(source: Source.File, severity: Diagnostic.Severity, converter: SourceLocationConverter) {
        self.source = source
        self.severity = severity
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    internal func collectFileScopeBindings(_ file: SourceFileSyntax) {
        dependencyAccessorBodies = manifestAccessorBodies(
            in: file,
            extendedTypes: ["Target.Dependency", "PackageDescription.Target.Dependency"],
            static: true
        )
        for statement in Lint.Syntax.Conditional.statements(file.statements) {
            guard let variable = statement.item.as(VariableDeclSyntax.self) else { continue }
            for binding in variable.bindings {
                guard let pattern = binding.pattern.as(IdentifierPatternSyntax.self),
                    let initializer = binding.initializer?.value
                else { continue }
                fileScopeBindings[pattern.identifier.text] = initializer
            }
        }
    }

    private func resolvedElements(
        of expression: ExprSyntax,
        visited: Swift::Set<Swift::String> = []
    ) -> [ExprSyntax] {
        if let array = expression.as(ArrayExprSyntax.self) {
            return array.elements.map(\.expression)
        }
        if let reference = expression.as(DeclReferenceExprSyntax.self) {
            let name = reference.baseName.text
            guard !visited.contains(name), let bound = fileScopeBindings[name] else {
                unhandledSourceShape = "unresolved dependency array reference '\(name)'"
                return []
            }
            return resolvedElements(of: bound, visited: visited.union([name]))
        }
        if let sequence = expression.as(SequenceExprSyntax.self) {
            var result: [ExprSyntax] = []
            for element in sequence.elements where element.as(BinaryOperatorExprSyntax.self) == nil {
                result.append(contentsOf: resolvedElements(of: element, visited: visited))
            }
            return result
        }
        unhandledSourceShape =
            "computed dependency array '\(expression.trimmedDescription)'"
        return []
    }

    private func flaggedPosition(
        of element: ExprSyntax,
        visited: Swift::Set<Swift::String> = []
    ) -> AbsolutePosition? {
        if let literal = element.as(StringLiteralExprSyntax.self) {
            return literal.positionAfterSkippingLeadingTrivia
        }
        if let call = element.as(FunctionCallExprSyntax.self),
            let member = call.calledExpression.as(MemberAccessExprSyntax.self),
            member.declName.baseName.text == "byName"
        {
            return call.positionAfterSkippingLeadingTrivia
        }
        if let reference = element.as(DeclReferenceExprSyntax.self) {
            let name = reference.baseName.text
            guard !visited.contains(name), let bound = fileScopeBindings[name] else {
                unhandledSourceShape = "unresolved target dependency reference '\(name)'"
                return nil
            }
            guard bound.is(StringLiteralExprSyntax.self) else {
                unhandledSourceShape =
                    "computed target dependency '\(bound.trimmedDescription)'"
                return nil
            }
            return reference.positionAfterSkippingLeadingTrivia
        }
        if element.is(MemberAccessExprSyntax.self) {
            let classification = manifestBareStringDependencyClassification(
                element,
                accessorBodies: dependencyAccessorBodies,
                unhandledSourceShape: &unhandledSourceShape
            )
            guard classification.handled else { return nil }
            return classification.isBare ? element.positionAfterSkippingLeadingTrivia : nil
        }
        if let call = element.as(FunctionCallExprSyntax.self),
            let member = call.calledExpression.as(MemberAccessExprSyntax.self),
            ["target", "product", "plugin"].contains(member.declName.baseName.text)
        {
            return nil
        }
        unhandledSourceShape =
            "unhandled target dependency '\(element.trimmedDescription)'"
        return nil
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard
            let member = node.calledExpression.as(MemberAccessExprSyntax.self),
            manifestTargetFactories.contains(member.declName.baseName.text)
        else {
            return .visitChildren
        }
        for argument in node.arguments where argument.label?.text == "dependencies" {
            for element in resolvedElements(of: argument.expression) {
                guard let position = flaggedPosition(of: element) else { continue }
                emit(at: position)
            }
        }
        return .visitChildren
    }

    private func emit(at position: AbsolutePosition) {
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
                identifier: "bare string dependency",
                message: manifestBareStringDependencyMessage
            )
        )
    }
}
