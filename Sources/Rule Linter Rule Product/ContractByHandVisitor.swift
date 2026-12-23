#if Command
    import Lint
    import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftParser
    internal import SwiftSyntax

    internal enum ContractByHandVisitor {
        struct Finding {
            let contract: Swift::String
            let position: AbsolutePosition
        }
    }

    extension ContractByHandVisitor {
        static func routers(
            in tree: SourceFileSyntax,
            requirements: [Swift::String: Swift::Set<Swift::String>]
        ) -> [Finding] {
            conformances(of: "HTTP.Routable", in: tree).filter { requirements[$0.contract + ".Interface"] != nil }
        }

        static func derived(in tree: SourceFileSyntax) -> [Swift::String] {
            conformances(of: "HTTP.Interface", in: tree).map(\.contract)
        }

        static func derived(root: Swift::String) -> [Swift::String] {
            guard let sources = ManifestPackageSources.of(root: root) else { return [] }
            return sources.paths.compactMap { Lint.Rule.Scope.File.text(at: root + "/" + $0) }
                .filter { $0.contains("HTTP.Interface") }
                .flatMap { derived(in: Parser.parse(source: $0)) }
        }

        static func closures(in tree: SourceFileSyntax, root: Swift::String?) -> [Finding] {
            var built: [(name: Swift::String, position: AbsolutePosition)] = []
            Lint.Syntax.walk(in: tree) { node in
                guard let call = node.as(FunctionCallExprSyntax.self), byClosures(call), let name = type(built: call) else {
                    return .visitChildren
                }
                built.append((name, call.positionAfterSkippingLeadingTrivia))
                return .visitChildren
            }
            guard !built.isEmpty else { return [] }
            let contracts = Swift::Set(derived(in: tree) + (root.map { derived(root: $0) } ?? []))
            return built.compactMap { call in
                contracts.sorted().first { $0 == call.name || $0.hasSuffix("." + call.name) }
                    .map { Finding(contract: $0, position: call.position) }
            }
        }

        private static func conformances(of protocolName: Swift::String, in tree: SourceFileSyntax) -> [Finding] {
            var found: [Finding] = []
            Lint.Syntax.walk(in: tree) { node in
                let declared: (name: Swift::String, clause: InheritanceClauseSyntax?)? =
                    if let node = node.as(ExtensionDeclSyntax.self) {
                        (unqualified(node.extendedType.trimmedDescription), node.inheritanceClause)
                    } else if let node = node.as(StructDeclSyntax.self) {
                        (nested(node.name.text, in: Syntax(node)), node.inheritanceClause)
                    } else {
                        nil
                    }
                guard let declared, let clause = declared.clause else { return .visitChildren }
                for inherited in clause.inheritedTypes {
                    let written = inherited.type.trimmedDescription.split(separator: " ").last.map(Swift::String.init) ?? ""
                    guard unqualified(written) == protocolName else { continue }
                    found.append(Finding(contract: declared.name, position: inherited.positionAfterSkippingLeadingTrivia))
                }
                return .visitChildren
            }
            return found
        }

        private static func byClosures(_ call: FunctionCallExprSyntax) -> Swift::Bool {
            guard !call.arguments.contains(where: { $0.label?.text == "sending" || $0.label?.text == "over" }) else {
                return false
            }
            return call.trailingClosure != nil || call.arguments.contains { $0.expression.is(ClosureExprSyntax.self) }
        }

        private static func type(built call: FunctionCallExprSyntax) -> Swift::String? {
            var callee = unqualified(call.calledExpression.trimmedDescription)
            if callee.hasSuffix(".init") { callee.removeLast(".init".count) }
            guard callee == "Self" || callee == "self" || callee.isEmpty else { return callee }
            var current = Syntax(call).parent
            while let node = current {
                if let node = node.as(ExtensionDeclSyntax.self) { return unqualified(node.extendedType.trimmedDescription) }
                if let node = node.as(StructDeclSyntax.self) { return nested(node.name.text, in: Syntax(node)) }
                current = node.parent
            }
            return nil
        }

        private static func nested(_ name: Swift::String, in node: Syntax) -> Swift::String {
            Lint.Source.Index.owner(of: node).map { unqualified($0) + "." + name } ?? name
        }

        private static func unqualified(_ spelled: Swift::String) -> Swift::String {
            spelled.split(separator: ".", omittingEmptySubsequences: false)
                .map { component in component.split(separator: ":").last.map(Swift::String.init) ?? "" }
                .joined(separator: ".")
        }
    }
#endif
