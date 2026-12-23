#if Command
    internal import Byte
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import Package_Manager_Model
    internal import Rule_Definitions
    internal import SwiftSyntax

    internal final class ManifestBareStringDependencyVisitor {
        let source: Source.File
        let severity: Diagnostic.Severity
        let converter: SourceLocationConverter
        private(set) var matches: [Diagnostic.Record] = []
        private(set) var unhandledSourceShape: Swift::String?

        private var fileScopeBindings: [Swift::String: ExprSyntax] = [:]
        private var dependencyAccessorBodies: [Swift::String: ExprSyntax] = [:]

        init(source: Source.File, severity: Diagnostic.Severity, converter: SourceLocationConverter) {
            self.source = source
            self.severity = severity
            self.converter = converter
        }
    }

    extension ManifestBareStringDependencyVisitor {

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

        internal func read(_ tree: some SyntaxProtocol) {
            let targets = Lint.Syntax.collect(
                FunctionCallExprSyntax.self,
                in: tree,
                where: { node in
                    guard let member = node.calledExpression.as(MemberAccessExprSyntax.self) else { return false }
                    return manifestTargetFactories.contains(member.declName.baseName.text)
                }
            )
            for node in targets {
                read(target: node)
            }
        }

        private func read(target node: FunctionCallExprSyntax) {
            for argument in node.arguments where argument.label?.text == "dependencies" {
                for element in resolvedElements(of: argument.expression) {
                    guard let position = flaggedPosition(of: element) else { continue }
                    emit(at: position)
                }
            }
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
                    message: Guidance.Rule<Lint.Place>.`bare string dependency`.message()
                )
            )
        }
    }
#endif
