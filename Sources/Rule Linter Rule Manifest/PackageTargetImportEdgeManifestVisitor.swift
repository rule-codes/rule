#if Command
    internal import Path
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule
    package import SwiftSyntax
    internal import Package

    package struct PackageTargetImportEdgeManifestVisitor {
        package private(set) var manifest = PackageTargetImportEdgeManifest()

        package init(tree: some SyntaxProtocol) {
            Lint.Syntax.walk(in: tree) { node in
                guard let call = node.as(FunctionCallExprSyntax.self), visit(call) else { return .visitChildren }
                return .skipChildren
            }
        }
    }

    extension PackageTargetImportEdgeManifestVisitor {

        private func stringLiteralValue(_ expression: ExprSyntax) -> Swift::String? {
            guard let literal = expression.as(StringLiteralExprSyntax.self) else { return nil }
            var out = ""
            for segment in literal.segments {
                guard let text = segment.as(StringSegmentSyntax.self) else { return nil }
                out += text.content.text
            }
            return out
        }

        private func argument(
            _ node: FunctionCallExprSyntax,
            labeled label: Swift::String
        ) -> ExprSyntax? {
            for argument in node.arguments where argument.label?.text == label {
                return argument.expression
            }
            return nil
        }

        private func dependency(
            from expression: ExprSyntax
        ) -> Manifest.Target.Dependency? {
            if let name = stringLiteralValue(expression) {
                return .byName(name)
            }
            guard let call = expression.as(FunctionCallExprSyntax.self),
                let member = call.calledExpression.as(MemberAccessExprSyntax.self),
                let nameExpression = argument(call, labeled: "name"),
                let name = stringLiteralValue(nameExpression)
            else { return nil }
            switch member.declName.baseName.text {
            case "target": return .target(name)
            case "product": return .product(name)
            case "byName": return .byName(name)
            default: return nil
            }
        }

        private func strings(in expression: ExprSyntax?) -> [Swift::String] {
            guard let array = expression?.as(ArrayExprSyntax.self) else { return [] }
            return array.elements.compactMap { stringLiteralValue($0.expression) }
        }

        private func copied(in expression: ExprSyntax?) -> [Swift::String] {
            guard let array = expression?.as(ArrayExprSyntax.self) else { return [] }
            return array.elements.compactMap { element in
                guard let call = element.expression.as(FunctionCallExprSyntax.self),
                    let member = call.calledExpression.as(MemberAccessExprSyntax.self),
                    ["copy", "embedInCode"].contains(member.declName.baseName.text),
                    let path = call.arguments.first?.expression
                else { return nil }
                return stringLiteralValue(path)
            }
        }

        private mutating func visit(_ node: FunctionCallExprSyntax) -> Swift::Bool {
            guard let member = node.calledExpression.as(MemberAccessExprSyntax.self) else {
                return false
            }
            switch member.declName.baseName.text {
            case "package":
                if let expression = argument(node, labeled: "url"),
                    let url = stringLiteralValue(expression)
                {
                    manifest.urlDependencies.append(url)
                } else if let expression = argument(node, labeled: "path"),
                    let path = stringLiteralValue(expression)
                {
                    manifest.pathDependencies.append(path)
                }

            case "library":
                if let nameExpression = argument(node, labeled: "name"),
                    let name = stringLiteralValue(nameExpression),
                    let targetsExpression = argument(node, labeled: "targets"),
                    let array = targetsExpression.as(ArrayExprSyntax.self)
                {
                    var members: Swift::Set<Swift::String> = []
                    for element in array.elements {
                        if let target = stringLiteralValue(element.expression) {
                            members.insert(Package::Package.Module(of: target).name)
                        }
                    }
                    manifest.products[name] = members
                }

            case "target", "executableTarget", "testTarget", "macro":
                guard let nameExpression = argument(node, labeled: "name"),
                    let name = stringLiteralValue(nameExpression)
                else { break }
                var target = Manifest.Target()
                target.name = name
                target.position = nameExpression.positionAfterSkippingLeadingTrivia
                switch member.declName.baseName.text {
                case "executableTarget": target.kind = .executableTarget
                case "testTarget": target.kind = .testTarget
                case "macro": target.kind = .macro
                default: target.kind = .target
                }
                if let pathExpression = argument(node, labeled: "path"),
                    let path = stringLiteralValue(pathExpression)
                {
                    target.explicitPath = Path::Path(checking: path)
                }
                if let dependenciesExpression = argument(node, labeled: "dependencies"),
                    let array = dependenciesExpression.as(ArrayExprSyntax.self)
                {
                    for element in array.elements {
                        if let dependency = dependency(from: element.expression) {
                            target.dependencies.append(dependency)
                        }
                    }
                }
                target.uncompiled =
                    (strings(in: argument(node, labeled: "exclude")) + copied(in: argument(node, labeled: "resources")))
                    .map { $0.split(separator: "/").joined(separator: "/") }
                manifest.targets.append(target)
                return true

            case "plugin":
                return true

            default:
                break
            }
            return false
        }
    }
#endif
