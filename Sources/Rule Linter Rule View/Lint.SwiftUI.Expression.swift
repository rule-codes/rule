#if Command
    internal import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    public import SwiftSyntax

    extension Lint.SwiftUI {

        public enum Expression {}
    }

    extension Lint.SwiftUI.Expression {

        public static func isWithAnimation(_ call: FunctionCallExprSyntax) -> Swift::Bool {
            let callee = call.calledExpression
            if let reference = callee.as(DeclReferenceExprSyntax.self) {
                return reference.baseName.text == "withAnimation"
            }
            if let member = callee.as(MemberAccessExprSyntax.self),
                member.declName.baseName.text == "withAnimation",
                member.base?.trimmedDescription == "SwiftUI"
            {
                return true
            }
            return false
        }

        public static func animates(_ call: FunctionCallExprSyntax) -> Swift::Bool {
            let body =
                call.trailingClosure ?? call.arguments.last?.expression.as(ClosureExprSyntax.self)
            guard let body, !body.statements.isEmpty else { return false }
            return body.statements.allSatisfy { statement in
                guard let send = statement.item.as(FunctionCallExprSyntax.self),
                    let member = send.calledExpression.as(MemberAccessExprSyntax.self),
                    member.declName.baseName.text == "send",
                    let base = member.base?.trimmedDescription
                else { return false }
                return base == "store" || base == "self.store"
            }
        }

        public static func isInsideWithAnimation(_ node: some SyntaxProtocol) -> Swift::Bool {
            var current = node.parent
            while let parent = current {
                if let call = parent.as(FunctionCallExprSyntax.self), isWithAnimation(call) { return true }
                if parent.is(DeclSyntax.self) { return false }
                current = parent.parent
            }
            return false
        }

        public static func isOutermostStoreBinding(_ member: MemberAccessExprSyntax) -> Swift::Bool {
            var outer = ExprSyntax(member)
            while let parent = outer.parent?.as(ExprSyntax.self) {
                if let next = parent.as(MemberAccessExprSyntax.self), next.base?.id == outer.id { return false }
                if let call = parent.as(FunctionCallExprSyntax.self), call.calledExpression.id == outer.id {
                    if outer.id == member.id { return false }
                } else if receiver(of: parent)?.id != outer.id {
                    break
                }
                outer = parent
            }
            var current = member.base
            while let inner = current {
                if inner.is(FunctionCallExprSyntax.self) { return false }
                guard let next = receiver(of: inner) else { break }
                current = next
            }
            return isStoreBinding(member.base)
        }

        public static func isStoreBinding(_ expression: ExprSyntax?) -> Swift::Bool {
            var current = expression
            while let node = current {
                if let reference = node.as(DeclReferenceExprSyntax.self) {
                    return isStoreProjection(reference.baseName.text, from: Syntax(node))
                }
                if let member = node.as(MemberAccessExprSyntax.self), member.declName.baseName.text.hasPrefix("$") {
                    return member.base?.trimmedDescription == "self"
                        && isStoreProjection(member.declName.baseName.text, from: Syntax(node))
                }
                current = receiver(of: node)
            }
            return false
        }

        static func receiver(of expression: ExprSyntax) -> ExprSyntax? {
            if let member = expression.as(MemberAccessExprSyntax.self) { return member.base }
            if let element = expression.as(SubscriptCallExprSyntax.self) { return element.calledExpression }
            if let call = expression.as(FunctionCallExprSyntax.self) { return call.calledExpression }
            if let forced = expression.as(ForceUnwrapExprSyntax.self) { return forced.expression }
            if let optional = expression.as(OptionalChainingExprSyntax.self) { return optional.expression }
            return nil
        }

        static func isStoreProjection(_ projection: Swift::String, from node: Syntax) -> Swift::Bool {
            guard projection.hasPrefix("$") else { return false }
            let name = Swift::String(projection.dropFirst())
            return name == "store" || declaration(of: name, from: node).map { isStore($0.variable, $0.binding) } == true
        }

        static func declaration(
            of name: Swift::String,
            from node: Syntax
        ) -> (variable: VariableDeclSyntax, binding: PatternBindingSyntax)? {
            var current = node
            while let parent = current.parent {
                if let statements = parent.as(CodeBlockItemListSyntax.self) {
                    let earlier = statements.prefix { $0.id != current.id }.compactMap { $0.item.as(VariableDeclSyntax.self) }
                    if let found = declaration(of: name, in: earlier.reversed()) { return found }
                }
                if let block = parent.as(MemberBlockSyntax.self) {
                    if let found = declaration(of: name, in: block.members.compactMap { $0.decl.as(VariableDeclSyntax.self) }) {
                        return found
                    }
                    if let owner = block.parent, let type = Lint.Scope.Declaration.qualified(type: owner) {
                        let others = Lint.Syntax.collect(MemberBlockSyntax.self, in: owner.root)
                            .filter { $0.parent.flatMap { Lint.Scope.Declaration.qualified(type: $0) } == type }
                            .flatMap { $0.members.compactMap { $0.decl.as(VariableDeclSyntax.self) } }
                        if let found = declaration(of: name, in: others) { return found }
                    }
                }
                current = parent
            }
            return nil
        }

        static func declaration(
            of name: Swift::String,
            in variables: some Swift::Sequence<VariableDeclSyntax>
        ) -> (variable: VariableDeclSyntax, binding: PatternBindingSyntax)? {
            for variable in variables {
                for binding in variable.bindings where binding.pattern.trimmedDescription == name {
                    return (variable, binding)
                }
            }
            return nil
        }

        static func isStore(_ variable: VariableDeclSyntax, _ binding: PatternBindingSyntax) -> Swift::Bool {
            if Lint.Rule.Scope.Index.attributed(variable.attributes, ["Bindable"]) { return true }
            let types: Swift::Set<Swift::String> = ["Store", "StoreOf"]
            if let annotation = binding.typeAnnotation {
                return types.contains(Lint.Scope.Declaration.leaf(annotation.type))
            }
            guard let value = binding.initializer?.value.as(FunctionCallExprSyntax.self),
                let callee = name(of: value.calledExpression)
            else { return false }
            return types.contains(callee)
        }

        public static func name(of callee: ExprSyntax) -> Swift::String? {
            if let reference = callee.as(DeclReferenceExprSyntax.self) {
                return reference.baseName.text
            }
            if let specialized = callee.as(GenericSpecializationExprSyntax.self) {
                return name(of: specialized.expression)
            }
            return nil
        }

        public static func isBinding(_ expression: ExprSyntax?) -> Swift::Bool {
            var current = expression
            while let node = current {
                if let reference = node.as(DeclReferenceExprSyntax.self) {
                    return reference.baseName.text.hasPrefix("$")
                }
                if let member = node.as(MemberAccessExprSyntax.self) {
                    if member.declName.baseName.text.hasPrefix("$") { return true }
                    current = member.base
                    continue
                }
                if let call = node.as(FunctionCallExprSyntax.self) {
                    current = call.calledExpression
                    continue
                }
                if let element = node.as(SubscriptCallExprSyntax.self) {
                    current = element.calledExpression
                    continue
                }
                if let forced = node.as(ForceUnwrapExprSyntax.self) {
                    current = forced.expression
                    continue
                }
                if let optional = node.as(OptionalChainingExprSyntax.self) {
                    current = optional.expression
                    continue
                }
                return false
            }
            return false
        }

        public static func isStable(_ expression: ExprSyntax) -> Swift::Bool {
            if let literal = expression.as(StringLiteralExprSyntax.self) {
                return literal.segments.allSatisfy { $0.is(StringSegmentSyntax.self) }
            }
            if expression.is(IntegerLiteralExprSyntax.self)
                || expression.is(FloatLiteralExprSyntax.self)
                || expression.is(BooleanLiteralExprSyntax.self)
                || expression.is(NilLiteralExprSyntax.self)
            {
                return true
            }
            if let prefix = expression.as(PrefixOperatorExprSyntax.self),
                prefix.operator.text == "-"
            {
                return prefix.expression.is(IntegerLiteralExprSyntax.self)
                    || prefix.expression.is(FloatLiteralExprSyntax.self)
            }
            if let member = expression.as(MemberAccessExprSyntax.self) {
                guard let base = member.base else { return true }
                return isTypeReference(base)
            }
            return false
        }

        public static func isTypeReference(_ expression: ExprSyntax) -> Swift::Bool {
            if let reference = expression.as(DeclReferenceExprSyntax.self) {
                let text = reference.baseName.text
                guard let first = text.first else { return false }
                return text == "Self" || first.isUppercase
            }
            if let member = expression.as(MemberAccessExprSyntax.self), let base = member.base {
                guard let first = member.declName.baseName.text.first, first.isUppercase else { return false }
                return isTypeReference(base)
            }
            if let specialized = expression.as(GenericSpecializationExprSyntax.self) {
                return isTypeReference(specialized.expression)
            }
            return expression.is(TypeExprSyntax.self)
        }

        public static func isFunctionType(_ type: TypeSyntax) -> Swift::Bool {
            var current = type
            while true {
                if current.is(FunctionTypeSyntax.self) { return true }
                if let attributed = current.as(AttributedTypeSyntax.self) {
                    current = attributed.baseType
                } else if let optional = current.as(OptionalTypeSyntax.self) {
                    current = optional.wrappedType
                } else if let unwrapped = current.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
                    current = unwrapped.wrappedType
                } else if let tuple = current.as(TupleTypeSyntax.self), tuple.elements.count == 1,
                    let only = tuple.elements.first, only.firstName == nil
                {
                    current = only.type
                } else {
                    return false
                }
            }
        }

        public static func isInsideToolbar(_ node: some SyntaxProtocol) -> Swift::Bool {
            var current: Syntax? = Syntax(node).parent
            while let ancestor = current {
                if ancestor.is(DeclSyntax.self) && !ancestor.is(VariableDeclSyntax.self) {
                    return false
                }
                if let closure = ancestor.as(ClosureExprSyntax.self), isToolbarBuilder(closure) {
                    return true
                }
                current = ancestor.parent
            }
            return false
        }

        static func isToolbarBuilder(_ closure: ClosureExprSyntax) -> Swift::Bool {
            var owner: Syntax? = closure.parent
            if let argument = owner?.as(LabeledExprSyntax.self) {
                owner = argument.parent?.parent
            } else if let element = owner?.as(MultipleTrailingClosureElementSyntax.self) {
                owner = element.parent?.parent
            }
            guard let call = owner?.as(FunctionCallExprSyntax.self) else { return false }
            let callee = call.calledExpression
            if let member = callee.as(MemberAccessExprSyntax.self) {
                return member.declName.baseName.text == "toolbar"
            }
            if let name = name(of: callee) {
                return name == "ToolbarItem" || name == "ToolbarItemGroup"
            }
            return false
        }
    }
#endif
