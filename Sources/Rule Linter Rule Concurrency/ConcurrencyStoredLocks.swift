#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal struct ConcurrencyStoredLocks {
        struct Stored {
            let position: AbsolutePosition
            let kind: `Concurrency Lock Kind`
        }

        let local: Swift::Bool
        private(set) var stored: [Stored] = []
        private(set) var boxes: [AbsolutePosition] = []

        init(in tree: SourceFileSyntax, local: Swift::Bool = false) {
            self.local = local
            Lint.Syntax.walk(in: tree) { node in
                if let declaration = node.as(VariableDeclSyntax.self) {
                    collect(declaration)
                } else if let type = node.as(ClassDeclSyntax.self) {
                    collect(type)
                }
                return .visitChildren
            }
        }

        private mutating func collect(_ node: VariableDeclSyntax) {
            guard local || concurrencyIsKept(node) else { return }
            for binding in node.bindings where concurrencyIsStored(binding) {
                guard let kind = `Concurrency Lock Kind`(binding: binding) ?? unsafeKind(binding) else { continue }
                stored.append(Stored(position: node.positionAfterSkippingLeadingTrivia, kind: kind))
            }
        }

        private func unsafeKind(_ binding: PatternBindingSyntax) -> `Concurrency Lock Kind`? {
            guard local, let call = binding.initializer?.value.as(UnsafeExprSyntax.self)?.expression.as(FunctionCallExprSyntax.self)
            else { return nil }
            return `Concurrency Lock Kind`(call: call)
        }

        private mutating func collect(_ node: ClassDeclSyntax) {
            guard let parameters = node.genericParameterClause?.parameters.map(\.name.text) else { return }
            let bindings = node.memberBlock.members.compactMap { $0.decl.as(VariableDeclSyntax.self) }
                .filter { declaration in
                    !declaration.modifiers.contains { $0.name.tokenKind == .keyword(.static) || $0.name.tokenKind == .keyword(.class) }
                }
                .flatMap(\.bindings)
                .filter(concurrencyIsStored)
            guard !bindings.isEmpty, bindings.allSatisfy({ Self.boxes($0, parameters) }) else { return }
            boxes.append(node.name.positionAfterSkippingLeadingTrivia)
        }

        private static func boxes(_ binding: PatternBindingSyntax, _ parameters: [Swift::String]) -> Swift::Bool {
            guard let kind = `Concurrency Lock Kind`(binding: binding), kind != .other, kind != .dispatch else { return false }
            if let type = binding.typeAnnotation?.type {
                return concurrencyGenericArguments(type).contains { argument in
                    concurrencyTypePath(argument).map { $0.count == 1 && parameters.contains($0[0]) } ?? false
                }
            }
            guard let call = binding.initializer?.value.as(FunctionCallExprSyntax.self),
                let generic = call.calledExpression.as(GenericSpecializationExprSyntax.self)
            else { return false }
            return generic.genericArgumentClause.arguments.contains { argument in
                guard case .type(let type) = argument.argument else { return false }
                return concurrencyTypePath(type).map { $0.count == 1 && parameters.contains($0[0]) } ?? false
            }
        }
    }
#endif
