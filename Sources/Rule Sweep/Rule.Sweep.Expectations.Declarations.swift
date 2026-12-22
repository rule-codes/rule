import Rule
import SwiftParser
import SwiftSyntax

extension Rule.Sweep.Expectations {
    struct Declared: Sendable {
        var bodies: [Swift.String: Swift.Set<[Word]>] = [:]
        var shapes: [Swift.String: Swift.Set<[Word]>] = [:]
    }

    final class Declarations: SyntaxVisitor {
        var found = Declared()
        var types: [Swift.String] = []

        func add(_ name: Swift.String, _ node: some SyntaxProtocol) {
            found.bodies[Words.plain(name), default: []].insert(types.map(Word.name) + Words()(node))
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
            return .skipChildren
        }

        override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
            add(types.last ?? "init", node)
            return .skipChildren
        }

        override func visit(_ node: SubscriptDeclSyntax) -> SyntaxVisitorContinueKind {
            add(types.last ?? "subscript", node)
            return .skipChildren
        }

        override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
            for binding in node.bindings {
                if let name = binding.pattern.as(IdentifierPatternSyntax.self) { add(name.identifier.text, node) }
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

extension Rule.Sweep.Expectations.Declared {
    init(_ text: Swift.String) {
        let reader = Rule.Sweep.Expectations.Declarations(viewMode: .sourceAccurate)
        reader.walk(Parser.parse(source: text))
        self = reader.found
    }

    mutating func merge(_ other: Self) {
        bodies.merge(other.bodies) { $0.union($1) }
        shapes.merge(other.shapes) { $0.union($1) }
    }

    func names(renamedIn later: Self) -> Swift.Set<Swift.String> {
        let gone = bodies.keys.filter { later.bodies[$0] == nil }
        let bodies = later.hidden(later.bodies.keys.filter { self.bodies[$0] == nil })
        return Swift.Set(gone.filter { !hidden([$0]).isDisjoint(with: bodies) })
    }

    private func hidden(_ names: [Swift.String]) -> Swift.Set<[Rule.Sweep.Expectations.Word]> {
        var found: Swift.Set<[Rule.Sweep.Expectations.Word]> = []
        for name in names {
            for body in (shapes[name] ?? []).union(bodies[name] ?? []) where body.count > 2 { found.insert(body.map { $0.hiding([name]) }) }
        }
        return found
    }
}
