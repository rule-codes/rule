#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum `Testing Recorded Reference` {
    }

    extension `Testing Recorded Reference` {
        static func found(in tree: some SyntaxProtocol) -> [AbsolutePosition] {
            let places = places(in: tree)
            var found: [AbsolutePosition] = []
            Lint.Syntax.walk(in: tree) { node in
                if let call = node.as(FunctionCallExprSyntax.self) {
                    if records(call) || writes(call) && reaches(Syntax(call), places) {
                        found.append(call.positionAfterSkippingLeadingTrivia)
                        return .skipChildren
                    }
                } else if let sequence = node.as(SequenceExprSyntax.self), switchesOn(sequence) {
                    found.append(sequence.positionAfterSkippingLeadingTrivia)
                }
                return .visitChildren
            }
            return found
        }

        private static func records(_ call: FunctionCallExprSyntax) -> Swift::Bool {
            guard let argument = call.arguments.first(where: { $0.label?.text == "record" }) else { return false }
            return ["true", ".all", ".missing", ".failed"].contains(argument.expression.trimmedDescription)
        }

        private static func switchesOn(_ sequence: SequenceExprSyntax) -> Swift::Bool {
            let elements = Swift::Array(sequence.elements)
            guard elements.count == 3, elements[1].is(AssignmentExprSyntax.self), elements[2].trimmedDescription == "true" else {
                return false
            }
            return elements[0].lastToken(viewMode: .sourceAccurate)?.text == "isRecording"
        }

        private static func writes(_ call: FunctionCallExprSyntax) -> Swift::Bool {
            guard let names = TestingUntimedTestSignal.chain(call.calledExpression) else {
                guard let member = call.calledExpression.as(MemberAccessExprSyntax.self) else { return false }
                let base = member.base?.as(MemberAccessExprSyntax.self)?.declName.baseName.text
                return ["write", "createFile"].contains { $0 == member.declName.baseName.text || $0 == base }
            }
            return names.suffix(2).contains { ["write", "Write", "createFile"].contains($0) }
        }

        private static func places(in tree: some SyntaxProtocol) -> Swift::Set<Swift::String> {
            var declared: [(name: Swift::String, body: Syntax)] = []
            Lint.Syntax.walk(in: tree) { node in
                if let binding = node.as(PatternBindingSyntax.self), let pattern = binding.pattern.as(IdentifierPatternSyntax.self) {
                    declared.append((pattern.identifier.text, Syntax(binding)))
                } else if let function = node.as(FunctionDeclSyntax.self), let clause = function.signature.returnClause,
                    !["Void", "()"].contains(clause.type.trimmedDescription), let body = function.body
                {
                    declared.append((function.name.text, Syntax(body)))
                }
                return .visitChildren
            }
            var places: Swift::Set<Swift::String> = []
            var grown = true
            while grown {
                grown = false
                for (name, body) in declared where !places.contains(name) && reaches(body, places) {
                    places.insert(name)
                    grown = true
                }
            }
            return places
        }

        private static func reaches(_ node: Syntax, _ places: Swift::Set<Swift::String>) -> Swift::Bool {
            if Lint.Syntax.contains(MacroExpansionExprSyntax.self, in: node, where: { ["filePath", "file"].contains($0.macroName.text) }) {
                return true
            }
            return Lint.Syntax.contains(DeclReferenceExprSyntax.self, in: node, where: { places.contains($0.baseName.text) })
        }
    }
#endif
