#if Command
    import Lint
    import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal struct ConcurrencyLockValueEscape {
        let locks: [Swift::String: TypeSyntax]
        let classes: [Swift::String: Swift::Bool]
        let index: Lint.Source.Index
    }

    extension ConcurrencyLockValueEscape {

        func escapes(in tree: SourceFileSyntax) -> [AbsolutePosition] {
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree).flatMap { node -> [AbsolutePosition] in
                guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
                    ["withLock", "withLockUnchecked"].contains(member.declName.baseName.text),
                    let base = member.base,
                    let name = Self.name(of: base),
                    let value = locks[name],
                    isUnprotected(value),
                    let closure = node.trailingClosure ?? node.arguments.last?.expression.as(ClosureExprSyntax.self)
                else { return [] }
                return Self.escapes(in: closure)
            }
        }

        private static func name(of base: ExprSyntax) -> Swift::String? {
            if let reference = base.as(DeclReferenceExprSyntax.self) { return reference.baseName.text }
            if let member = base.as(MemberAccessExprSyntax.self) { return member.declName.baseName.text }
            return nil
        }

        private func isUnprotected(_ type: TypeSyntax) -> Swift::Bool {
            if let existential = type.as(SomeOrAnyTypeSyntax.self), existential.someOrAnySpecifier.text == "any" {
                guard let name = concurrencyLeafName(existential.constraint) else { return false }
                return concurrencyDeclaresProtocol(name, index: index) && !concurrencyRefinesSendable(name, index: index)
            }
            guard let identifier = type.as(IdentifierTypeSyntax.self) else { return false }
            let name = identifier.name.text
            let arguments = identifier.genericArgumentClause?.arguments.count ?? 0
            guard arguments == index.generics(of: name).count else { return false }
            let declaredSendable: Swift::Bool
            if let local = classes[name] {
                declaredSendable = local
            } else if index.kinds(of: name) == [.class] {
                declaredSendable = false
            } else {
                return false
            }
            return !declaredSendable && !concurrencyRefinesSendable(name, index: index)
        }

        private static func escapes(in closure: ClosureExprSyntax) -> [AbsolutePosition] {
            let parameter: Swift::String
            if let signature = closure.signature?.parameterClause {
                switch signature {
                case .simpleInput(let list):
                    guard let first = list.first else { return [] }
                    parameter = first.name.text

                case .parameterClause(let clause):
                    guard let first = clause.parameters.first else { return [] }
                    parameter = (first.secondName ?? first.firstName).text
                }
            } else {
                parameter = "$0"
            }
            var aliases: Swift::Set<Swift::String> = [parameter]
            var found: [AbsolutePosition] = []
            let statements = closure.statements
            for statement in statements {
                let item = statement.item
                if statements.count == 1, let expression = item.as(ExprSyntax.self) {
                    if Self.refers(expression, to: aliases) { found.append(expression.positionAfterSkippingLeadingTrivia) }
                    continue
                }
                if let declaration = item.as(VariableDeclSyntax.self) {
                    for binding in declaration.bindings {
                        guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { continue }
                        if let value = binding.initializer?.value, Self.refers(value, to: aliases) {
                            aliases.insert(name)
                        } else {
                            aliases.remove(name)
                        }
                    }
                    continue
                }
                if let assignment = Self.assignedName(item) {
                    if assignment == parameter {
                        aliases = [parameter]
                    } else {
                        aliases.remove(assignment)
                    }
                    continue
                }
                for returned in concurrencyReturnExpressions(in: item) where Self.refers(returned, to: aliases) {
                    found.append(returned.positionAfterSkippingLeadingTrivia)
                }
            }
            return found
        }

        private static func refers(_ expression: ExprSyntax, to names: Swift::Set<Swift::String>) -> Swift::Bool {
            var expression = expression
            while let parenthesized = expression.as(TupleExprSyntax.self), parenthesized.elements.count == 1,
                let only = parenthesized.elements.first, only.label == nil
            {
                expression = only.expression
            }
            guard let reference = expression.as(DeclReferenceExprSyntax.self) else { return false }
            return names.contains(reference.baseName.text)
        }

        private static func assignedName(_ item: CodeBlockItemSyntax.Item) -> Swift::String? {
            if let infix = item.as(InfixOperatorExprSyntax.self), infix.operator.is(AssignmentExprSyntax.self) {
                return infix.leftOperand.as(DeclReferenceExprSyntax.self)?.baseName.text
            }
            guard let assignment = concurrencyAssignment(item.as(SequenceExprSyntax.self)) else { return nil }
            return assignment.target.as(DeclReferenceExprSyntax.self)?.baseName.text
        }
    }
#endif
