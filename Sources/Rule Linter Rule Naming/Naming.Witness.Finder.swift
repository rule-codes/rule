internal import File_System
internal import Lint
internal import Linter_Rule_Scope
internal import SwiftParser
internal import SwiftSyntax
internal import Synchronization

extension Naming.Witness {
    internal final class Finder: SyntaxVisitor {
        let conformances: [Swift::String: [Swift::String]]
        let known: [Swift::String: Contract]
        var spans: [Range<AbsolutePosition>] = []
        private var cache: [Swift::String: Swift::Set<Swift::String>] = [:]

        init(conformances: [Swift::String: [Swift::String]], known: [Swift::String: Contract]) {
            self.conformances = conformances
            self.known = known
            super.init(viewMode: .sourceAccurate)
        }

        private func requirements(of name: Swift::String) -> Swift::Set<Swift::String> {
            let leaf = Naming.Witness.path(name).split(separator: ".").last.map(Swift::String.init) ?? name
            if let hit = cache[leaf] { return hit }
            let found = Naming.Witness.requirements(of: conformances[leaf] ?? [], in: known)
            cache[leaf] = found
            return found
        }

        private func check(_ owner: Swift::String, _ block: MemberBlockSyntax) {
            let requirements = requirements(of: owner)
            guard !requirements.isEmpty else { return }
            for member in Naming.Witness.members(block) {
                guard let key = Naming.Witness.key(member), requirements.contains(key) else { continue }
                spans.append(member.positionAfterSkippingLeadingTrivia..<Self.head(member))
            }
        }

        static func head(_ decl: DeclSyntax) -> AbsolutePosition {
            if let function = decl.as(FunctionDeclSyntax.self), let body = function.body { return body.position }
            if let initializer = decl.as(InitializerDeclSyntax.self), let body = initializer.body { return body.position }
            if let subscriptDecl = decl.as(SubscriptDeclSyntax.self), let accessors = subscriptDecl.accessorBlock {
                return accessors.position
            }
            if let variable = decl.as(VariableDeclSyntax.self), let accessors = variable.bindings.first?.accessorBlock {
                return accessors.position
            }
            if let group = decl.asProtocol((any DeclGroupSyntax).self) { return group.memberBlock.position }
            return decl.endPositionBeforeTrailingTrivia
        }

        override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
            check(node.name.text, node.memberBlock)
            return .visitChildren
        }

        override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
            check(node.name.text, node.memberBlock)
            return .visitChildren
        }

        override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
            check(node.name.text, node.memberBlock)
            return .visitChildren
        }

        override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
            check(node.name.text, node.memberBlock)
            return .visitChildren
        }

        override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
            check(node.extendedType.trimmedDescription, node.memberBlock)
            return .visitChildren
        }

        override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
            .skipChildren
        }
    }
}
