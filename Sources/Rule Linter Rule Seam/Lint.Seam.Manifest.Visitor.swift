#if Command
    internal import Git
    internal import Path
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Seam.Manifest {

        internal struct Visitor {
            var manifest = Lint.Seam.Manifest()
            private let reader: Rule_Linter_Rule_Manifest::Manifest.Reader

            init(in tree: SourceFileSyntax) {
                reader = Rule_Linter_Rule_Manifest::Manifest.Reader(of: tree)
                for node in Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree) {
                    visit(node)
                }
            }
        }
    }

    extension Lint.Seam.Manifest.Visitor {
        private mutating func visit(_ node: FunctionCallExprSyntax) {
            if node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == "Package" {
                manifest.name = text(of: "name", in: node)
                manifest.anchor = Syntax(node)
            }
            if let member = node.calledExpression.as(MemberAccessExprSyntax.self) {
                record(member.declName.baseName.text, node)
            }
        }

        private mutating func record(_ factory: Swift::String, _ node: FunctionCallExprSyntax) {
            switch factory {
            case "target", "executableTarget", "testTarget":
                guard node.arguments.contains(where: { $0.label?.text == "name" }), !Rule_Linter_Rule_Manifest::Manifest.Reader.isDependency(node) else { return }
                guard let name = text(of: "name", in: node) else {
                    manifest.unsupported = "a target whose name is neither a string literal nor a constant of an extension of String"
                    return
                }
                switch factory {
                case "target": manifest.libraries.insert(name)
                case "executableTarget": manifest.executables.insert(name)
                default: manifest.tests.insert(name)
                }
                if let path = text(of: "path", in: node) { manifest.paths[name] = path }
                manifest.dependencies[name] = dependencies(of: node)
                manifest.declarations[name] = Syntax(node)

            case "package":
                guard let url = text(of: "url", in: node) ?? text(of: "path", in: node) else { return }
                let isPath = text(of: "url", in: node) == nil
                var identity = Swift::String(url.split(separator: "/").last ?? Substring(url))
                if identity.hasSuffix(".git") { identity.removeLast(".git".count) }
                manifest.packages.append(
                    Lint.Seam.Manifest.Package(
                        identity: text(of: "name", in: node) ?? identity.lowercased(),
                        url: isPath ? nil : Git::Git.Remote.Location(rawValue: url),
                        path: isPath ? Path::Path(checking: url) : nil,
                        node: Syntax(node)
                    )
                )

            case "executable":
                manifest.executables.formUnion(strings(of: "targets", in: node))

            default:
                break
            }
        }

        private func dependencies(of node: FunctionCallExprSyntax) -> [Lint.Seam.Manifest.Dependency] {
            guard let array = node.arguments.first(where: { $0.label?.text == "dependencies" })?.expression.as(ArrayExprSyntax.self)
            else { return [] }
            return array.elements.compactMap { element in
                let node = Syntax(element.expression)
                let expression = reader.dependency(element.expression)
                if let name = reader.text(expression) {
                    return Lint.Seam.Manifest.Dependency(name: name, package: nil, node: node)
                }
                guard let call = expression.as(FunctionCallExprSyntax.self), let name = text(of: "name", in: call)
                else { return nil }
                return Lint.Seam.Manifest.Dependency(name: name, package: text(of: "package", in: call), node: node)
            }
        }

        private func text(of label: Swift::String, in node: FunctionCallExprSyntax) -> Swift::String? {
            node.arguments.first { $0.label?.text == label }.flatMap { reader.text($0.expression) }
        }

        private func strings(of label: Swift::String, in node: FunctionCallExprSyntax) -> [Swift::String] {
            guard let array = node.arguments.first(where: { $0.label?.text == label })?.expression.as(ArrayExprSyntax.self)
            else { return [] }
            return array.elements.compactMap { reader.text($0.expression) }
        }
    }
#endif
