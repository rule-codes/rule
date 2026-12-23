#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `lock value escape` = Lint.Rule(.`lock value escape`, suppression: .next) { source in
            let declarations = ConcurrencyLockDeclarations(in: source.tree)
            let escape = ConcurrencyLockValueEscape(
                locks: declarations.locks,
                classes: declarations.classes,
                index: source.index
            )
            return escape.escapes(in: source.tree).map { Lint.Rule.Site(at: $0) }
        }
    }

    internal struct ConcurrencyLockDeclarations {
        private(set) var locks: [Swift::String: TypeSyntax] = [:]
        private(set) var classes: [Swift::String: Swift::Bool] = [:]

        init(in tree: SourceFileSyntax) {
            Lint.Syntax.walk(in: tree) { node in
                if let type = node.as(ClassDeclSyntax.self) {
                    collect(type)
                } else if let binding = node.as(PatternBindingSyntax.self) {
                    collect(binding)
                } else if let parameter = node.as(FunctionParameterSyntax.self) {
                    collect(parameter)
                }
                return .visitChildren
            }
        }
    }

    extension ConcurrencyLockDeclarations {

        private static let lockNames: Swift::Set<Swift::String> = ["Lock", "Mutex"]

        private mutating func collect(_ node: ClassDeclSyntax) {
            let sendable =
                node.inheritanceClause?.inheritedTypes.contains { inherited in
                    concurrencyLeafName(inherited.type) == "Sendable"
                } ?? false
            classes[node.name.text] = (classes[node.name.text] ?? false) || sendable
        }

        private mutating func collect(_ node: PatternBindingSyntax) {
            guard let name = node.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { return }
            if let type = node.typeAnnotation?.type, let value = Self.value(of: type) {
                locks[name] = value
            } else if let call = node.initializer?.value.as(FunctionCallExprSyntax.self), let value = Self.value(of: call) {
                locks[name] = value
            }
        }

        private mutating func collect(_ node: FunctionParameterSyntax) {
            let name = (node.secondName ?? node.firstName).text
            if let value = Self.value(of: node.type) { locks[name] = value }
        }

        private static func value(of type: TypeSyntax) -> TypeSyntax? {
            guard let leaf = concurrencyLeafName(type), lockNames.contains(leaf) else { return nil }
            return concurrencyGenericArguments(type).first
        }

        private static func value(of call: FunctionCallExprSyntax) -> TypeSyntax? {
            let callee = call.calledExpression
            let generic: GenericSpecializationExprSyntax? = callee.as(GenericSpecializationExprSyntax.self)
            let base = generic?.expression ?? callee
            let name =
                base.as(DeclReferenceExprSyntax.self)?.baseName.text
                ?? base.as(MemberAccessExprSyntax.self)?.declName.baseName.text
            guard let name, lockNames.contains(name) else { return nil }
            if let generic, let first = generic.genericArgumentClause.arguments.first, case .type(let type) = first.argument {
                return type
            }
            guard call.arguments.count == 1, let argument = call.arguments.first, argument.label == nil,
                let constructed = argument.expression.as(FunctionCallExprSyntax.self)?.calledExpression
                    .as(DeclReferenceExprSyntax.self)
            else { return nil }
            return TypeSyntax(IdentifierTypeSyntax(name: .identifier(constructed.baseName.text)))
        }
    }
#endif
