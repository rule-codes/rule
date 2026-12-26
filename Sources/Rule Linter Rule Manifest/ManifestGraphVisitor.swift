#if Command
    internal import Git
    internal import Path
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax
    internal import Lint_Rule_Package

    private let manifestGraphTargetFactories: [Swift::String: Manifest.Graph.Kind] = [
        "target": .regular,
        "macro": .macro,
        "executableTarget": .executable,
        "testTarget": .test,
        "systemLibrary": .other,
        "binaryTarget": .other,
        "plugin": .other,
    ]

    internal final class ManifestGraphVisitor {
        private(set) var graph = Manifest.Graph()
        private(set) var unhandledSourceShape: Swift::String?
        private var stringStaticAccessorBodies: [Swift::String: ExprSyntax] = [:]
        private var stringInstanceAccessorBodies: [Swift::String: ExprSyntax] = [:]
        private var dependencyAccessorBodies: [Swift::String: ExprSyntax] = [:]

        init(accessorsOf file: SourceFileSyntax) {
            let stringTypes: Swift::Set<Swift::String> = ["String", "Swift.String"]
            stringStaticAccessorBodies = manifestAccessorBodies(in: file, extendedTypes: stringTypes, static: true)
            stringInstanceAccessorBodies = manifestAccessorBodies(in: file, extendedTypes: stringTypes, static: false)
            dependencyAccessorBodies = manifestAccessorBodies(
                in: file,
                extendedTypes: ["Target.Dependency", "PackageDescription.Target.Dependency"],
                static: true
            )
        }
    }

    extension ManifestGraphVisitor {
        private func trait(_ expression: ExprSyntax) -> Swift::String? {
            if expression.is(StringLiteralExprSyntax.self) { return quietlyResolved(expression) }
            guard let call = expression.as(FunctionCallExprSyntax.self),
                call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "trait",
                let name = call.arguments.first(where: { $0.label?.text == "name" })
            else { return nil }
            return quietlyResolved(name.expression)
        }

        private func quietlyResolved(_ expression: ExprSyntax) -> Swift::String? {
            var ignored: Swift::String?
            return manifestResolvedString(
                expression,
                staticAccessors: stringStaticAccessorBodies,
                instanceAccessors: stringInstanceAccessorBodies,
                unhandledSourceShape: &ignored
            )
        }

        private func resolved(_ expression: ExprSyntax) -> Swift::String? {
            manifestResolvedString(
                expression,
                staticAccessors: stringStaticAccessorBodies,
                instanceAccessors: stringInstanceAccessorBodies,
                unhandledSourceShape: &unhandledSourceShape
            )
        }

        private func recordProduct(_ node: FunctionCallExprSyntax, executable: Swift::Bool = false) {
            guard let nameArgument = node.arguments.first(where: { $0.label?.text == "name" }),
                let name = resolved(nameArgument.expression),
                let targetsArgument = node.arguments.first(where: { $0.label?.text == "targets" })
            else { return }
            guard let array = targetsArgument.expression.as(ArrayExprSyntax.self) else {
                unhandledSourceShape =
                    unhandledSourceShape
                    ?? "computed product targets '\(targetsArgument.expression.trimmedDescription)'"
                return
            }
            let product = Manifest.Graph.Product(
                name: name,
                targets: array.elements.compactMap { resolved($0.expression) },
                position: nameArgument.expression.positionAfterSkippingLeadingTrivia,
                dynamic: node.arguments.contains { argument in
                    argument.label?.text == "type"
                        && argument.expression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "dynamic"
                }
            )
            if executable { graph.executables.append(product) } else { graph.products.append(product) }
        }

        private func recordTarget(_ node: FunctionCallExprSyntax, kind: Manifest.Graph.Kind) {
            guard let nameArgument = node.arguments.first(where: { $0.label?.text == "name" }),
                let name = resolved(nameArgument.expression)
            else { return }
            var edges: [Manifest.Graph.Edge] = []
            for argument in node.arguments where argument.label?.text == "dependencies" {
                let shape = unhandledSourceShape
                defer { if kind == .test { unhandledSourceShape = shape } }
                guard let array = argument.expression.as(ArrayExprSyntax.self) else {
                    unhandledSourceShape =
                        unhandledSourceShape
                        ?? "computed target dependencies '\(argument.expression.trimmedDescription)'"
                    continue
                }
                for element in array.elements {
                    edges += self.edges(element.expression, visited: [])
                }
            }
            let path = node.arguments.first(where: { $0.label?.text == "path" })
                .flatMap { $0.expression.as(StringLiteralExprSyntax.self) }
                .flatMap(\.content).flatMap { Path::Path(checking: $0) }
            graph.targets.append(
                .init(
                    name: name,
                    kind: kind,
                    path: path,
                    position: nameArgument.expression.positionAfterSkippingLeadingTrivia,
                    edges: edges,
                    c: kind == .other && calleeName(node) == "systemLibrary"
                        || node.arguments.contains { argument in
                            ["publicHeadersPath", "cSettings", "cxxSettings"].contains(argument.label?.text ?? "")
                        }
                )
            )
        }

        private func recordDependency(_ node: FunctionCallExprSyntax) {
            let address = node.arguments.first { ["url", "path", "id"].contains($0.label?.text ?? "") }
            guard let address, let text = quietlyResolved(address.expression) else { return }
            var last = Swift::String(text.split(separator: "/").last ?? "")
            if address.label?.text == "id" { last = Swift::String(text.split(separator: ".").last ?? "") }
            if last.hasSuffix(".git") { last.removeLast(4) }
            graph.dependencies.append(
                .init(
                    identity: last.lowercased(),
                    owner: address.label?.text == "url" ? Git.Remote.Location(rawValue: text).flatMap(manifestForeignPackageOwner) : nil,
                    name: node.arguments.first { $0.label?.text == "name" }.flatMap { quietlyResolved($0.expression) }?
                        .lowercased(),
                    path: address.label?.text == "path" ? Path::Path(checking: text) : nil,
                    traits: node.arguments.contains { $0.label?.text == "traits" },
                    requested: requestedTraits(node.arguments.first { $0.label?.text == "traits" }?.expression),
                    position: node.positionAfterSkippingLeadingTrivia
                )
            )
        }

        private func requestedTraits(_ expression: ExprSyntax?) -> Swift::Set<Swift::String> {
            guard let array = expression?.as(ArrayExprSyntax.self) else { return [] }
            var names: Swift::Set<Swift::String> = []
            for element in array.elements {
                if let literal = element.expression.as(StringLiteralExprSyntax.self) {
                    if let text = literal.content { names.insert(text) }
                } else if let call = element.expression.as(FunctionCallExprSyntax.self), calleeName(call) == "trait",
                    let name = call.arguments.first(where: { $0.label?.text == "name" })?.expression
                        .as(StringLiteralExprSyntax.self).flatMap(\.content)
                {
                    names.insert(name)
                }
            }
            return names
        }

        private func calleeName(_ node: FunctionCallExprSyntax) -> Swift::String? {
            node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
        }

        private func edges(_ expression: ExprSyntax, visited: Swift::Set<Swift::String>) -> [Manifest.Graph.Edge] {
            let position = expression.positionAfterSkippingLeadingTrivia
            if let literal = expression.as(StringLiteralExprSyntax.self) {
                guard let text = literal.content else {
                    unhandledSourceShape =
                        unhandledSourceShape ?? "interpolated target dependency '\(expression.trimmedDescription)'"
                    return []
                }
                return [.init(reference: .target(text), traits: [], position: position)]
            }
            if let call = expression.as(FunctionCallExprSyntax.self),
                let member = call.calledExpression.as(MemberAccessExprSyntax.self)
            {
                let traits = call.arguments.first(where: { $0.label?.text == "condition" }).map { conditionTraits($0.expression) } ?? []
                switch member.declName.baseName.text {
                case "target", "byName":
                    guard
                        let nameArgument = call.arguments.first(where: { $0.label?.text == "name" || $0.label == nil }),
                        let name = resolved(nameArgument.expression)
                    else { return [] }
                    return [.init(reference: .target(name), traits: traits, position: position)]

                case "product":
                    guard
                        let nameArgument = call.arguments.first(where: { $0.label?.text == "name" }),
                        let name = resolved(nameArgument.expression)
                    else { return [] }
                    let package =
                        call.arguments.first(where: { $0.label?.text == "package" }).flatMap { resolved($0.expression) } ?? name
                    return [.init(reference: .product(name, package: package), traits: traits, position: position)]

                default:
                    break
                }
            }
            if let member = expression.as(MemberAccessExprSyntax.self), member.base == nil {
                let name = member.declName.baseName.text
                guard !visited.contains(name), let body = dependencyAccessorBodies[name] else {
                    unhandledSourceShape = unhandledSourceShape ?? "unresolved target dependency accessor '\(name)'"
                    return []
                }
                return edges(body, visited: visited.union([name]))
            }
            unhandledSourceShape =
                unhandledSourceShape ?? "unhandled target dependency '\(expression.trimmedDescription)'"
            return []
        }

        private func conditionTraits(_ expression: ExprSyntax) -> [Swift::String] {
            guard let call = expression.as(FunctionCallExprSyntax.self),
                call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "when",
                let traits = call.arguments.first(where: { $0.label?.text == "traits" })?.expression.as(ArrayExprSyntax.self)
            else { return [] }
            return traits.elements.compactMap { quietlyResolved($0.expression) }
        }
    }

    extension ManifestGraphVisitor {

        func read(_ tree: some SyntaxProtocol) {
            for node in Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree) {
                read(node)
            }
        }

        private func read(_ node: FunctionCallExprSyntax) {
            if node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == "Package" {
                if let nameArgument = node.arguments.first(where: { $0.label?.text == "name" }) {
                    graph.name = resolved(nameArgument.expression)
                    graph.position = nameArgument.expression.positionAfterSkippingLeadingTrivia
                }
                if let traits = node.arguments.first(where: { $0.label?.text == "traits" })?.expression.as(ArrayExprSyntax.self) {
                    graph.traits = traits.elements.compactMap { trait($0.expression) }
                    for element in traits.elements {
                        guard let call = element.expression.as(FunctionCallExprSyntax.self),
                            let callee = call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text,
                            let enabled = call.arguments.first(where: { $0.label?.text == "enabledTraits" })?
                                .expression.as(ArrayExprSyntax.self)
                        else { continue }
                        let names = enabled.elements.compactMap { quietlyResolved($0.expression) }
                        if callee == "default" {
                            graph.defaults = names
                        } else if let name = trait(element.expression) {
                            graph.enabled[name] = names
                        }
                    }
                }
            }
            if let member = node.calledExpression.as(MemberAccessExprSyntax.self), member.base == nil {
                if member.declName.baseName.text == "package" { recordDependency(node) }
                if member.declName.baseName.text == "plugin",
                    let package = node.arguments.first(where: { $0.label?.text == "package" }).flatMap({ quietlyResolved($0.expression) })
                {
                    graph.pluginPackages.insert(package.lowercased())
                }
            }
            guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
                !Manifest.Reader.isDependency(node)
            else { return }
            let calleeName = member.declName.baseName.text
            if calleeName == "library" {
                recordProduct(node)
            } else if calleeName == "executable" {
                recordProduct(node, executable: true)
            } else if let kind = manifestGraphTargetFactories[calleeName] {
                recordTarget(node, kind: kind)
            }
        }
    }
#endif
