#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {

        public static let `clone-less box` = Lint.Rule(.`clone-less box`) { source in
            CloneLessBoxVisitor.found(in: source.tree)
        }
    }

    internal enum CloneLessBoxVisitor {
    }

    extension CloneLessBoxVisitor {

        private struct Candidate {
            let name: Swift::String
            let suppressed: Swift::Bool
            let assignsBox: Swift::Bool
            let token: TokenSyntax
        }

        static func found(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            var candidates: [Candidate] = []
            Lint.Syntax.walk(in: tree) { node in
                if let function = node.as(FunctionDeclSyntax.self) {
                    candidates += candidate(
                        name: function.name.text,
                        token: function.name,
                        genericParameters: function.genericParameterClause,
                        whereClause: function.genericWhereClause,
                        body: function.body
                    )
                    return .skipChildren
                }
                if let initializer = node.as(InitializerDeclSyntax.self) {
                    candidates += candidate(
                        name: "init",
                        token: initializer.initKeyword,
                        genericParameters: initializer.genericParameterClause,
                        whereClause: initializer.genericWhereClause,
                        body: initializer.body
                    )
                    return .skipChildren
                }
                return .visitChildren
            }
            let twinNames = Swift::Set(candidates.filter { !$0.suppressed }.map(\.name))
            return
                candidates
                .filter { $0.suppressed && $0.assignsBox && !twinNames.contains($0.name) }
                .map { Lint.Rule.Site($0.token) }
        }

        private static func candidate(
            name: Swift::String,
            token: TokenSyntax,
            genericParameters: GenericParameterClauseSyntax?,
            whereClause: GenericWhereClauseSyntax?,
            body: CodeBlockSyntax?
        ) -> [Candidate] {
            guard let body else { return [] }
            return [
                Candidate(
                    name: name,
                    suppressed: suppressesOwnParameter(genericParameters, whereClause),
                    assignsBox: assignsSharedBox(body),
                    token: token
                )
            ]
        }

        private static func suppressesOwnParameter(
            _ genericParameters: GenericParameterClauseSyntax?,
            _ whereClause: GenericWhereClauseSyntax?
        ) -> Swift::Bool {
            guard let genericParameters else { return false }
            var ownNames: Swift::Set<Swift::String> = []
            for parameter in genericParameters.parameters {
                ownNames.insert(parameter.name.text)
                if let inherited = parameter.inheritedType, containsSuppressedCopyable(inherited) {
                    return true
                }
            }
            guard let whereClause else { return false }
            for requirement in whereClause.requirements {
                guard let conformance = requirement.requirement.as(ConformanceRequirementSyntax.self),
                    let subject = conformance.leftType.as(IdentifierTypeSyntax.self),
                    ownNames.contains(subject.name.text),
                    containsSuppressedCopyable(conformance.rightType)
                else { continue }
                return true
            }
            return false
        }

        private static func containsSuppressedCopyable(_ type: TypeSyntax) -> Swift::Bool {
            if let suppressed = type.as(SuppressedTypeSyntax.self) {
                return suppressed.type.trimmedDescription == "Copyable"
            }
            if let composition = type.as(CompositionTypeSyntax.self) {
                return composition.elements.contains { element in
                    element.type.as(SuppressedTypeSyntax.self)?.type.trimmedDescription == "Copyable"
                }
            }
            return false
        }

        private static func assignsSharedBox(_ body: CodeBlockSyntax) -> Swift::Bool {
            SharedBoxAssignmentFinder.found(in: body)
        }
    }
#endif
