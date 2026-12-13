internal import Rule
import SwiftParser
import SwiftSyntax

extension Rule.Conformance {
    package static func text(removingSendableFrom text: Swift.String, keys: Swift.Set<Swift.String>) -> Swift.String {
        let finder = Remover(keys: keys, viewMode: .sourceAccurate)
        finder.walk(Parser.parse(source: text))
        var bytes = Swift.Array(text.utf8)
        for range in finder.ranges.sorted(by: { $0.lowerBound > $1.lowerBound }) {
            bytes.removeSubrange(range)
        }
        return Swift.String(decoding: bytes, as: Swift.UTF8.self)
    }

    static func ranges(removingSendableFrom clause: InheritanceClauseSyntax) -> [Swift.Range<Swift.Int>] {
        let elements = Swift.Array(clause.inheritedTypes)
        let sendable = elements.indices.filter { index in
            !elements[index].type.is(AttributedTypeSyntax.self) && key(elements[index].type.trimmedDescription) == "Sendable"
        }
        guard !sendable.isEmpty else { return [] }
        if sendable.count == elements.count {
            return [clause.position.utf8Offset..<clause.endPositionBeforeTrailingTrivia.utf8Offset]
        }
        var ranges: [Swift.Range<Swift.Int>] = []
        for index in sendable {
            let element = elements[index]
            if element.trailingComma != nil {
                ranges.append(element.position.utf8Offset..<element.endPosition.utf8Offset)
            } else if let previous = (0..<index).last(where: { !sendable.contains($0) }), let comma = elements[previous].trailingComma {
                ranges.append(comma.position.utf8Offset..<element.endPositionBeforeTrailingTrivia.utf8Offset)
            }
        }
        return ranges
    }
}

private final class Remover: SyntaxVisitor {
    let keys: Swift.Set<Swift.String>
    var names: [Swift.String] = []
    var ranges: [Swift.Range<Swift.Int>] = []

    init(keys: Swift.Set<Swift.String>, viewMode: SyntaxTreeViewMode) {
        self.keys = keys
        super.init(viewMode: viewMode)
    }

    func enter(_ name: Swift.String, clause: InheritanceClauseSyntax?) {
        names.append(name)
        if let clause, keys.contains(Rule.Conformance.key(names.joined(separator: "."))) {
            ranges += Rule.Conformance.ranges(removingSendableFrom: clause)
        }
    }

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        enter(node.name.text, clause: node.inheritanceClause)
        return .visitChildren
    }
    override func visitPost(_ node: StructDeclSyntax) { names.removeLast() }

    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
        enter(node.name.text, clause: node.inheritanceClause)
        return .visitChildren
    }
    override func visitPost(_ node: EnumDeclSyntax) { names.removeLast() }

    override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
        enter(node.extendedType.trimmedDescription, clause: node.genericWhereClause == nil ? node.inheritanceClause : nil)
        return .visitChildren
    }
    override func visitPost(_ node: ExtensionDeclSyntax) { names.removeLast() }

    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
    override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
    override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
}
