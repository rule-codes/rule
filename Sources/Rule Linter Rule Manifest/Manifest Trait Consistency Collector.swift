#if Command
    internal import Path
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax
    internal import Lint_Rule_Package

    internal struct `Manifest Trait Consistency Collector` {
        struct Dependency {
            let name: Swift::String
            let position: AbsolutePosition
            let traits: Swift::Set<Swift::String>?
        }

        struct Target {
            let name: Swift::String
            let path: Path::Path?
            let defaultRoot: Swift::String
            let dependencies: [Dependency]
        }

        private(set) var traits: [Swift::String: [Swift::String]] = [:]

        private(set) var targets: [Target] = []

        private(set) var defines: [Swift::String: Swift::Set<Swift::String>] = [:]

        private(set) var unhandledSourceShape: Swift::String?

        private static let roots: [Swift::String: Swift::String] = [
            "target": "Sources", "executableTarget": "Sources", "macro": "Sources", "testTarget": "Tests",
        ]

        init(tree: some SyntaxProtocol) {
            Lint.Syntax.walk(in: tree) { node in
                guard let call = node.as(FunctionCallExprSyntax.self), read(call) else { return .visitChildren }
                return .skipChildren
            }
        }

        private mutating func read(_ node: FunctionCallExprSyntax) -> Swift::Bool {
            guard let member = node.calledExpression.as(MemberAccessExprSyntax.self) else { return false }
            let callee = member.declName.baseName.text
            if callee == "trait", !Self.isInside(Syntax(node), call: "package"),
                let name = Self.string(node, "name")
            {
                traits[name] = Self.strings(node.arguments.first { $0.label?.text == "enabledTraits" }?.expression) ?? []
            } else if let root = Self.roots[callee], let name = Self.string(node, "name") {
                var dependencies: [Dependency] = []
                for argument in node.arguments where argument.label?.text == "dependencies" {
                    guard let array = argument.expression.as(ArrayExprSyntax.self) else {
                        unhandledSourceShape = unhandledSourceShape ?? "computed target dependencies of '\(name)'"
                        continue
                    }
                    dependencies += array.elements.compactMap { dependency($0.expression) }
                }
                targets.append(Target(name: name, path: Self.string(node, "path").flatMap { Path::Path(checking: $0) }, defaultRoot: root, dependencies: dependencies))
                defines.merge(manifestTraitConsistencyDefines(in: node)) { $0.union($1) }
                return true
            }
            return false
        }

        private mutating func dependency(_ expression: ExprSyntax) -> Dependency? {
            let position = expression.positionAfterSkippingLeadingTrivia
            if let literal = expression.as(StringLiteralExprSyntax.self) {
                return literal.content.map {
                    Dependency(name: $0, position: position, traits: nil)
                }
            }
            guard let call = expression.as(FunctionCallExprSyntax.self),
                let callee = call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text,
                callee == "product" || callee == "byName",
                let name = Self.string(call, "name")
            else {
                if expression.as(FunctionCallExprSyntax.self) == nil {
                    unhandledSourceShape = unhandledSourceShape ?? "unhandled target dependency '\(expression.trimmedDescription)'"
                }
                return nil
            }
            let condition = call.arguments.first { $0.label?.text == "condition" }?.expression.as(FunctionCallExprSyntax.self)
            let traits = Self.strings(condition?.arguments.first { $0.label?.text == "traits" }?.expression).map(Swift::Set.init)
            return Dependency(name: name, position: position, traits: traits)
        }

        private static func isInside(_ node: Syntax, call name: Swift::String) -> Swift::Bool {
            var current = node.parent
            while let candidate = current {
                if let call = candidate.as(FunctionCallExprSyntax.self),
                    call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == name
                {
                    return true
                }
                current = candidate.parent
            }
            return false
        }

        private static func string(_ call: FunctionCallExprSyntax, _ label: Swift::String) -> Swift::String? {
            call.arguments.first { $0.label?.text == label }?.expression.as(StringLiteralExprSyntax.self)
                .flatMap(\.content)
        }

        private static func strings(_ expression: ExprSyntax?) -> [Swift::String]? {
            expression?.as(ArrayExprSyntax.self)?.elements.compactMap {
                $0.expression.as(StringLiteralExprSyntax.self).flatMap(\.content)
            }
        }
    }
#endif
