#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `foundation integration leaf target` = Lint.Rule(
            .`foundation integration leaf target`,
            observe: { source, severity in
                guard manifestIsPackageManifest(source.file.name.id, path: source.path.underlying, text: source.tree.description) else {
                    return Lint.Rule.Observation(
                        findings: [],
                        coverage: .measured,
                        applicability: .inapplicable
                    )
                }
                let visitor = ManifestFoundationIntegrationLeafnessVisitor(
                    source: source.file,
                    severity: severity,
                    converter: source.converter
                )
                visitor.collectManifestAccessors(source.tree)
                visitor.read(source.tree)
                let findings = visitor.resolvedMatches()
                let coverage: Lint.Rule.Coverage =
                    visitor.unhandledSourceShape.map {
                        .unmeasured(.unsupportedSourceShape($0))
                    } ?? .measured
                return Lint.Rule.Observation(findings: findings, coverage: coverage)
            }
        )
    }

    private let manifestFoundationIntegrationTargetFactories: Swift::Set<Swift::String> = [
        "target", "testTarget", "executableTarget", "macro", "plugin",
    ]

    private let manifestFoundationIntegrationSuffix = " Foundation Integration"

    internal final class ManifestFoundationIntegrationLeafnessVisitor {
        let source: Source.File
        let severity: Diagnostic.Severity
        let converter: SourceLocationConverter
        private var matches: [Diagnostic.Record] = []
        private var foundationIntegrationTargets: [FoundationIntegrationTarget] = []

        private var dependencyEdgesByDepender: [Swift::String: Swift::Set<Swift::String>] = [:]

        private var leafProductTargetLists: [[Swift::String]] = []
        private(set) var unhandledSourceShape: Swift::String?
        private var stringStaticAccessorBodies: [Swift::String: ExprSyntax] = [:]
        private var stringInstanceAccessorBodies: [Swift::String: ExprSyntax] = [:]
        private var dependencyAccessorBodies: [Swift::String: ExprSyntax] = [:]

        init(source: Source.File, severity: Diagnostic.Severity, converter: SourceLocationConverter) {
            self.source = source
            self.severity = severity
            self.converter = converter
        }
    }

    private func manifestFoundationIntegrationDependency(
        _ expression: ExprSyntax,
        dependencyAccessorBodies: [Swift::String: ExprSyntax],
        stringStaticAccessors: [Swift::String: ExprSyntax],
        stringInstanceAccessors: [Swift::String: ExprSyntax],
        visited: Swift::Set<Swift::String> = [],
        unhandledSourceShape: inout Swift::String?
    ) -> (handled: Swift::Bool, localTarget: Swift::String?) {
        if let literal = expression.as(StringLiteralExprSyntax.self) {
            guard let text = manifestStringLiteralText(literal) else {
                unhandledSourceShape =
                    unhandledSourceShape ?? "interpolated target dependency '\(expression.trimmedDescription)'"
                return (false, nil)
            }
            return (true, text)
        }

        if let call = expression.as(FunctionCallExprSyntax.self),
            let member = call.calledExpression.as(MemberAccessExprSyntax.self)
        {
            switch member.declName.baseName.text {
            case "target", "byName":
                guard
                    let nameArgument = call.arguments.first(where: {
                        $0.label?.text == "name" || $0.label == nil
                    }),
                    let name = manifestResolvedString(
                        nameArgument.expression,
                        staticAccessors: stringStaticAccessors,
                        instanceAccessors: stringInstanceAccessors,
                        unhandledSourceShape: &unhandledSourceShape
                    )
                else { return (false, nil) }
                return (true, name)

            case "product", "plugin":
                return (true, nil)

            default:
                break
            }
        }

        if let member = expression.as(MemberAccessExprSyntax.self), member.base == nil {
            let name = member.declName.baseName.text
            guard !visited.contains(name), let body = dependencyAccessorBodies[name] else {
                unhandledSourceShape =
                    unhandledSourceShape ?? "unresolved target dependency accessor '\(name)'"
                return (false, nil)
            }
            return manifestFoundationIntegrationDependency(
                body,
                dependencyAccessorBodies: dependencyAccessorBodies,
                stringStaticAccessors: stringStaticAccessors,
                stringInstanceAccessors: stringInstanceAccessors,
                visited: visited.union([name]),
                unhandledSourceShape: &unhandledSourceShape
            )
        }

        unhandledSourceShape =
            unhandledSourceShape
            ?? "unhandled target dependency '\(expression.trimmedDescription)'"
        return (false, nil)
    }

    extension ManifestFoundationIntegrationLeafnessVisitor {

        private struct FoundationIntegrationTarget {
            let name: Swift::String
            let position: AbsolutePosition
        }

        internal func collectManifestAccessors(_ file: SourceFileSyntax) {
            let stringTypes: Swift::Set<Swift::String> = ["String", "Swift.String"]
            stringStaticAccessorBodies = manifestAccessorBodies(
                in: file,
                extendedTypes: stringTypes,
                static: true
            )
            stringInstanceAccessorBodies = manifestAccessorBodies(
                in: file,
                extendedTypes: stringTypes,
                static: false
            )
            dependencyAccessorBodies = manifestAccessorBodies(
                in: file,
                extendedTypes: ["Target.Dependency", "PackageDescription.Target.Dependency"],
                static: true
            )
        }

        internal func read(_ tree: some SyntaxProtocol) {
            for node in Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree) {
                read(node)
            }
        }

        private func read(_ node: FunctionCallExprSyntax) {
            guard let member = node.calledExpression.as(MemberAccessExprSyntax.self) else {
                return
            }
            let calleeName = member.declName.baseName.text
            if calleeName == "library" || calleeName == "executable" {
                recordLeafProduct(node)
            } else if manifestFoundationIntegrationTargetFactories.contains(calleeName),
                !Manifest.Reader.isDependency(node)
            {
                recordTargetDecl(node)
            }
        }

        private func recordLeafProduct(_ node: FunctionCallExprSyntax) {
            for argument in node.arguments where argument.label?.text == "targets" {
                guard let array = argument.expression.as(ArrayExprSyntax.self) else {
                    unhandledSourceShape =
                        "computed product targets '\(argument.expression.trimmedDescription)'"
                    continue
                }
                var names: [Swift::String] = []
                for element in array.elements {
                    guard
                        let text = manifestResolvedString(
                            element.expression,
                            staticAccessors: stringStaticAccessorBodies,
                            instanceAccessors: stringInstanceAccessorBodies,
                            unhandledSourceShape: &unhandledSourceShape
                        )
                    else { continue }
                    names.append(text)
                }
                leafProductTargetLists.append(names)
            }
        }

        private func recordTargetDecl(_ node: FunctionCallExprSyntax) {
            guard
                let nameArgument = node.arguments.first(where: { $0.label?.text == "name" }),
                let name = manifestResolvedString(
                    nameArgument.expression,
                    staticAccessors: stringStaticAccessorBodies,
                    instanceAccessors: stringInstanceAccessorBodies,
                    unhandledSourceShape: &unhandledSourceShape
                )
            else { return }

            if name.hasSuffix(manifestFoundationIntegrationSuffix) {
                foundationIntegrationTargets.append(
                    FoundationIntegrationTarget(
                        name: name,
                        position: nameArgument.expression.positionAfterSkippingLeadingTrivia
                    )
                )
            }

            var referenced: Swift::Set<Swift::String> = []
            for argument in node.arguments where argument.label?.text == "dependencies" {
                guard let array = argument.expression.as(ArrayExprSyntax.self) else {
                    unhandledSourceShape =
                        "computed target dependencies '\(argument.expression.trimmedDescription)'"
                    continue
                }
                for element in array.elements {
                    let resolution = manifestFoundationIntegrationDependency(
                        element.expression,
                        dependencyAccessorBodies: dependencyAccessorBodies,
                        stringStaticAccessors: stringStaticAccessorBodies,
                        stringInstanceAccessors: stringInstanceAccessorBodies,
                        unhandledSourceShape: &unhandledSourceShape
                    )
                    guard resolution.handled else { continue }
                    if let target = resolution.localTarget {
                        referenced.insert(target)
                    }
                }
            }
            let isTestTarget =
                node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "testTarget"
            guard !isTestTarget else { return }
            dependencyEdgesByDepender[name, default: []].formUnion(referenced)
        }

        internal func resolvedMatches() -> [Diagnostic.Record] {
            let leafProductTargets = Swift::Set(leafProductTargetLists.compactMap { $0.count == 1 ? $0.first : nil })
            var dependers: [Swift::String: Swift::Set<Swift::String>] = [:]
            for (depender, referenced) in dependencyEdgesByDepender {
                for name in referenced { dependers[name, default: []].insert(depender) }
            }
            for target in foundationIntegrationTargets {
                let isLeafProduct = leafProductTargets.contains(target.name)
                let hasIncomingEdge = !(dependers[target.name] ?? []).subtracting([target.name]).isEmpty
                guard !isLeafProduct || hasIncomingEdge else { continue }
                let location = converter.location(for: target.position)
                matches.append(
                    Diagnostic.Record(
                        location: Source.Location(
                            fileID: source.name.id,
                            filePath: source.name.path,
                            line: Text.Line.Number(UInt(location.line)),
                            column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                        ),
                        severity: severity,
                        identifier: "foundation integration leaf target",
                        message: Guidance.Rule<Lint.Place>.`foundation integration leaf target`.message()
                    )
                )
            }
            return matches
        }
    }
#endif
