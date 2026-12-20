internal import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Seam.Manifest {

    internal struct Visitor {
        var manifest = Lint.Seam.Manifest()

        init(in tree: some SyntaxProtocol) {
            for node in Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree) {
                visit(node)
            }
        }

        private mutating func visit(_ node: FunctionCallExprSyntax) {
            if node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == "Package" {
                manifest.name = Self.text(of: "name", in: node)
                manifest.anchor = Syntax(node)
            }
            if let member = node.calledExpression.as(MemberAccessExprSyntax.self) {
                record(member.declName.baseName.text, node)
            }
        }

        private mutating func record(_ factory: Swift::String, _ node: FunctionCallExprSyntax) {
            switch factory {
            case "target", "executableTarget", "testTarget":
                guard node.arguments.contains(where: { $0.label?.text == "name" }), !Self.isDependency(node) else { return }
                guard let name = Self.text(of: "name", in: node) else {
                    manifest.unsupported = "a target named by something other than a string literal"
                    return
                }
                switch factory {
                case "target": manifest.libraries.insert(name)
                case "executableTarget": manifest.executables.insert(name)
                default: manifest.tests.insert(name)
                }
                if let path = Self.text(of: "path", in: node) { manifest.paths[name] = path }
                manifest.dependencies[name] = Self.dependencies(of: node)
                manifest.declarations[name] = Syntax(node)

            case "package":
                guard let url = Self.text(of: "url", in: node) ?? Self.text(of: "path", in: node) else { return }
                let isPath = Self.text(of: "url", in: node) == nil
                var identity = Swift::String(url.split(separator: "/").last ?? Substring(url))
                if identity.hasSuffix(".git") { identity.removeLast(".git".count) }
                manifest.packages.append(
                    Lint.Seam.Manifest.Package(
                        identity: Self.text(of: "name", in: node) ?? identity.lowercased(),
                        url: isPath ? nil : url,
                        path: isPath ? url : nil,
                        node: Syntax(node)
                    )
                )

            case "executable":
                manifest.executables.formUnion(Self.strings(of: "targets", in: node))

            default:
                break
            }
        }

        private static func isDependency(_ node: FunctionCallExprSyntax) -> Swift::Bool {
            var current = node.parent
            while let candidate = current {
                if let argument = candidate.as(LabeledExprSyntax.self) { return argument.label?.text == "dependencies" }
                if candidate.is(FunctionCallExprSyntax.self) { return false }
                current = candidate.parent
            }
            return false
        }

        private static func dependencies(of node: FunctionCallExprSyntax) -> [Lint.Seam.Manifest.Dependency] {
            guard let array = node.arguments.first(where: { $0.label?.text == "dependencies" })?.expression.as(ArrayExprSyntax.self)
            else { return [] }
            return array.elements.compactMap { element in
                let node = Syntax(element.expression)
                if let name = literal(element.expression) {
                    return Lint.Seam.Manifest.Dependency(name: name, package: nil, node: node)
                }
                guard let call = element.expression.as(FunctionCallExprSyntax.self), let name = text(of: "name", in: call)
                else { return nil }
                return Lint.Seam.Manifest.Dependency(name: name, package: text(of: "package", in: call), node: node)
            }
        }

        private static func text(of label: Swift::String, in node: FunctionCallExprSyntax) -> Swift::String? {
            node.arguments.first { $0.label?.text == label }.flatMap { literal($0.expression) }
        }

        private static func strings(of label: Swift::String, in node: FunctionCallExprSyntax) -> [Swift::String] {
            guard let array = node.arguments.first(where: { $0.label?.text == label })?.expression.as(ArrayExprSyntax.self)
            else { return [] }
            return array.elements.compactMap { literal($0.expression) }
        }

        private static func literal(_ expression: ExprSyntax) -> Swift::String? {
            guard let literal = expression.as(StringLiteralExprSyntax.self) else { return nil }
            let segments = literal.segments.compactMap { $0.as(StringSegmentSyntax.self)?.content.text }
            return segments.count == literal.segments.count ? segments.joined() : nil
        }
    }
}
