#if Command
    import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Sweep.Expectations {

        final class Declarations: SyntaxVisitor {
            var found = Declared()
            var types: [Swift.String] = []

            func add(_ name: Swift.String, _ node: some SyntaxProtocol) {
                found.bodies[Words.plain(name), default: []].insert(types.map(Word.name) + Words()(node))
            }

            func add(_ name: Swift.String, _ parameters: FunctionParameterClauseSyntax, returning result: ReturnClauseSyntax?) {
                let words = parameters.parameters.flatMap { Words()($0.type) + [.mark(",")] } + (result.map { Words()($0.type) } ?? [])
                found.signatures.insert(
                    Signature(name: Words.plain(name), labels: parameters.parameters.map { Words.plain($0.firstName.text) }, words: types.map(Word.name) + words)
                )
            }

            func enter(_ name: Swift.String, declaring block: MemberBlockSyntax? = nil) -> SyntaxVisitorContinueKind {
                let last = Words.plain(name.split(separator: ".").last.map(Swift.String.init) ?? name)
                if let block {
                    found.bodies[last, default: []].insert([.name(last)])
                    let shape = block.members.flatMap { Words()($0.decl.trimmed) }
                    if !shape.isEmpty { found.shapes[last, default: []].insert(shape) }
                }
                types.append(last)
                return .visitChildren
            }

            override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind { enter(node.name.text, declaring: node.memberBlock) }
            override func visitPost(_: StructDeclSyntax) { types.removeLast() }
            override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind { enter(node.name.text, declaring: node.memberBlock) }
            override func visitPost(_: EnumDeclSyntax) { types.removeLast() }
            override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind { enter(node.name.text, declaring: node.memberBlock) }
            override func visitPost(_: ClassDeclSyntax) { types.removeLast() }
            override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind { enter(node.name.text, declaring: node.memberBlock) }
            override func visitPost(_: ActorDeclSyntax) { types.removeLast() }
            override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind { enter(node.name.text, declaring: node.memberBlock) }
            override func visitPost(_: ProtocolDeclSyntax) { types.removeLast() }

            override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
                enter(node.extendedType.trimmedDescription)
            }
            override func visitPost(_: ExtensionDeclSyntax) { types.removeLast() }

            override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
                add(node.name.text, node)
                add(node.name.text, node.signature.parameterClause, returning: node.signature.returnClause)
                return .skipChildren
            }

            override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
                add(types.last ?? "init", node)
                add(types.last ?? "init", node.signature.parameterClause, returning: nil)
                return .skipChildren
            }

            override func visit(_ node: SubscriptDeclSyntax) -> SyntaxVisitorContinueKind {
                add(types.last ?? "subscript", node)
                return .skipChildren
            }

            override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
                for binding in node.bindings {
                    guard let name = binding.pattern.as(IdentifierPatternSyntax.self) else { continue }
                    add(name.identifier.text, node)
                    found.signatures.insert(Signature(name: Words.plain(name.identifier.text), labels: nil, words: types.map(Word.name)))
                }
                return .skipChildren
            }

            override func visit(_ node: EnumCaseDeclSyntax) -> SyntaxVisitorContinueKind {
                for element in node.elements { add(element.name.text, element) }
                return .skipChildren
            }

            override func visit(_ node: TypeAliasDeclSyntax) -> SyntaxVisitorContinueKind {
                add(node.name.text, node)
                return .skipChildren
            }

            override func visit(_ node: MacroDeclSyntax) -> SyntaxVisitorContinueKind {
                add(node.name.text, node)
                return .skipChildren
            }
        }
    }
#endif
