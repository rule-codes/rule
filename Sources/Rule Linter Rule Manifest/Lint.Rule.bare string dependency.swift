#if Command
    internal import Byte
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax
    internal import Lint_Rule_Package

    extension Lint.Rule {
        public static let `bare string dependency` = Lint.Rule(
            .`bare string dependency`,
            default: .error,
            observe: { source, severity in
                guard manifestIsPackageManifest(source) else {
                    return Lint.Rule.Observation(
                        findings: [],
                        coverage: .measured,
                        applicability: .inapplicable
                    )
                }
                if let shape = manifestUnmeasurableShape(source.tree) {
                    return Lint.Rule.Observation(
                        findings: [],
                        coverage: .unmeasured(.unsupportedSourceShape(shape))
                    )
                }
                let visitor = ManifestBareStringDependencyVisitor(
                    source: source.file,
                    severity: severity,
                    converter: source.converter
                )
                visitor.collectFileScopeBindings(source.tree)
                visitor.read(source.tree)
                let coverage: Lint.Rule.Coverage =
                    visitor.unhandledSourceShape.map {
                        .unmeasured(.unsupportedSourceShape($0))
                    } ?? .measured
                return Lint.Rule.Observation(findings: visitor.matches, coverage: coverage)
            }
        )
    }

    internal func manifestUnmeasurableShape(_ tree: SourceFileSyntax) -> Swift::String? {
        guard !tree.hasError else {
            return "the manifest does not parse"
        }
        let count = Lint.Syntax.collect(
            FunctionCallExprSyntax.self,
            in: tree,
            where: { node in
                node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == "Package"
            }
        ).count
        return count > 1
            ? "expected at most one Package initializer; found \(count)"
            : nil
    }

    internal let manifestTargetFactories: Swift::Set<Swift::String> = [
        "target", "testTarget", "executableTarget", "macro", "plugin",
    ]

    internal func manifestBareStringDependencyClassification(
        _ expression: ExprSyntax,
        accessorBodies: [Swift::String: ExprSyntax],
        visited: Swift::Set<Swift::String> = [],
        unhandledSourceShape: inout Swift::String?
    ) -> (handled: Swift::Bool, isBare: Swift::Bool) {
        if expression.is(StringLiteralExprSyntax.self) {
            return (true, true)
        }

        if let call = expression.as(FunctionCallExprSyntax.self),
            let member = call.calledExpression.as(MemberAccessExprSyntax.self)
        {
            switch member.declName.baseName.text {
            case "byName":
                return (true, true)

            case "target", "product", "plugin":
                return (true, false)

            default:
                break
            }
        }

        if let member = expression.as(MemberAccessExprSyntax.self), member.base == nil {
            let name = member.declName.baseName.text
            guard !visited.contains(name), let body = accessorBodies[name] else {
                unhandledSourceShape =
                    unhandledSourceShape ?? "unresolved target dependency accessor '\(name)'"
                return (false, false)
            }
            return manifestBareStringDependencyClassification(
                body,
                accessorBodies: accessorBodies,
                visited: visited.union([name]),
                unhandledSourceShape: &unhandledSourceShape
            )
        }

        unhandledSourceShape =
            unhandledSourceShape
            ?? "unhandled target dependency '\(expression.trimmedDescription)'"
        return (false, false)
    }
#endif
