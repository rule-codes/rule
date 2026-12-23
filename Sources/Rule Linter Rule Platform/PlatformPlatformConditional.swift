#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `canimport conditional` = Lint.Rule(.`canimport conditional`) { source in
            PlatformPlatformConditional.found(in: source.tree)
        }
    }

    internal let platformPlatformConditionalCLibraryModules: Swift::Set<Swift::String> = [
        "Darwin",
        "Glibc",
        "Musl",
        "Bionic",
        "Android",
        "WASILibc",
        "WinSDK",
        "ucrt",
        "CRT",
    ]

    internal let platformPlatformConditionalPlatformPrefixes: Swift::Set<Swift::String> =
        platformPlatformTokens.union(["Glibc", "Musl", "Bionic", "WinSDK"])

    internal func platformPlatformConditionalIsPlatformModuleName(_ name: Swift::String) -> Swift::Bool {
        if platformPlatformConditionalCLibraryModules.contains(name) { return false }
        if platformPlatformConditionalPlatformPrefixes.contains(name) { return true }
        if platformLayerImportForbiddenModules[name] != nil { return true }
        for prefix in platformPlatformConditionalPlatformPrefixes {
            if name.hasPrefix("\(prefix)_") { return true }
        }
        return false
    }

    internal enum PlatformPlatformConditional {}

    extension PlatformPlatformConditional {
        internal static func found(in tree: SourceFileSyntax) -> [Lint.Rule.Site] {
            var matches: [Lint.Rule.Site] = []
            Lint.Syntax.walk(in: tree) { node in
                guard let clause = node.as(IfConfigClauseSyntax.self), let condition = clause.condition,
                    !isPlatformGuarded(clause)
                else { return .visitChildren }
                for root in platformModules(in: condition) {
                    matches.append(Lint.Rule.Site(root))
                }
                return .visitChildren
            }
            return matches
        }

        private static func isPlatformGuarded(_ clause: IfConfigClauseSyntax) -> Swift::Bool {
            func mentionsOS(_ condition: ExprSyntax?) -> Swift::Bool {
                guard let condition else { return false }
                return condition.tokens(viewMode: .sourceAccurate).contains { $0.text == "os" }
            }
            var current = clause.parent
            while let candidate = current {
                if let outer = candidate.as(IfConfigClauseSyntax.self), mentionsOS(outer.condition) { return true }
                current = candidate.parent
            }
            return false
        }

        private static func rootModuleIdentifier(of expression: ExprSyntax) -> TokenSyntax? {
            if let identifier = expression.as(DeclReferenceExprSyntax.self) {
                return identifier.baseName
            }
            if let member = expression.as(MemberAccessExprSyntax.self) {
                guard let base = member.base else { return nil }
                return rootModuleIdentifier(of: base)
            }
            return nil
        }

        private static func platformModules(in expression: ExprSyntax) -> [TokenSyntax] {
            var roots: [TokenSyntax] = []
            if let call = expression.as(FunctionCallExprSyntax.self),
                let callee = call.calledExpression.as(DeclReferenceExprSyntax.self),
                callee.baseName.text == "canImport",
                let argument = call.arguments.first,
                let root = rootModuleIdentifier(of: argument.expression),
                platformPlatformConditionalIsPlatformModuleName(root.text)
            {
                roots.append(root)
            }
            if let sequence = expression.as(SequenceExprSyntax.self) {
                for element in sequence.elements {
                    roots += platformModules(in: element)
                }
            }
            if let infix = expression.as(InfixOperatorExprSyntax.self) {
                roots += platformModules(in: infix.leftOperand)
                roots += platformModules(in: infix.rightOperand)
            }
            if let prefix = expression.as(PrefixOperatorExprSyntax.self) {
                roots += platformModules(in: prefix.expression)
            }
            return roots
        }
    }
#endif
