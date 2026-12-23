#if Command
    internal import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Conformance {
        package static func text(
            removingSendableFrom text: Swift.String,
            keys: Swift.Set<Swift.String>,
            emptied: Swift.Bool = false
        ) -> Swift.String {
            var bytes = Swift.Array(text.utf8)
            let finder = Remover(keys: keys, emptied: emptied, bytes: bytes, viewMode: .sourceAccurate)
            finder.walk(Parser.parse(source: text))
            for range in finder.ranges.sorted(by: { $0.lowerBound > $1.lowerBound }) {
                bytes.removeSubrange(range)
            }
            return Swift.String(decoding: bytes, as: Swift.UTF8.self)
        }

        static func lines(holding range: Swift.Range<Swift.Int>, in bytes: [Swift.UInt8]) -> Swift.Range<Swift.Int>? {
            let newline = Swift.UInt8(ascii: "\n")
            func blank(_ byte: Swift.UInt8) -> Swift.Bool { byte == Swift.UInt8(ascii: " ") || byte == Swift.UInt8(ascii: "\t") }
            var start = range.lowerBound
            while start > 0, bytes[start - 1] != newline {
                guard blank(bytes[start - 1]) else { return nil }
                start -= 1
            }
            var end = range.upperBound
            while end < bytes.count, bytes[end] != newline {
                guard blank(bytes[end]) || bytes[end] == Swift.UInt8(ascii: "\r") else { return nil }
                end += 1
            }
            if end < bytes.count { end += 1 }
            if start >= 2, bytes[start - 1] == newline, bytes[start - 2] == newline, end == bytes.count || bytes[end] == newline {
                start -= 1
            }
            return start..<end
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
        let emptied: Swift.Bool
        let bytes: [Swift.UInt8]
        var names: [Swift.String] = []
        var ranges: [Swift.Range<Swift.Int>] = []

        init(keys: Swift.Set<Swift.String>, emptied: Swift.Bool, bytes: [Swift.UInt8], viewMode: SyntaxTreeViewMode) {
            self.keys = keys
            self.emptied = emptied
            self.bytes = bytes
            super.init(viewMode: viewMode)
        }

        @discardableResult
        func enter(_ name: Swift.String, clause: InheritanceClauseSyntax?) -> [Swift.Range<Swift.Int>] {
            names.append(name)
            guard let clause, keys.contains(Rule.Conformance.key(names.joined(separator: "."))) else { return [] }
            return Rule.Conformance.ranges(removingSendableFrom: clause)
        }

        override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
            ranges += enter(node.name.text, clause: node.inheritanceClause)
            return .visitChildren
        }
        override func visitPost(_ node: StructDeclSyntax) { names.removeLast() }

        override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
            ranges += enter(node.name.text, clause: node.inheritanceClause)
            return .visitChildren
        }
        override func visitPost(_ node: EnumDeclSyntax) { names.removeLast() }

        override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
            let clause = node.genericWhereClause == nil ? node.inheritanceClause : nil
            let found = enter(node.extendedType.trimmedDescription, clause: clause)
            let whole = clause.map { [$0.position.utf8Offset..<$0.endPositionBeforeTrailingTrivia.utf8Offset] }
            if emptied, !found.isEmpty, found == whole, node.memberBlock.members.isEmpty, node.attributes.isEmpty, node.modifiers.isEmpty,
                let lines = Rule.Conformance.lines(
                    holding: node.positionAfterSkippingLeadingTrivia.utf8Offset..<node.endPositionBeforeTrailingTrivia.utf8Offset,
                    in: bytes
                )
            {
                ranges.append(lines)
                return .skipChildren
            }
            ranges += found
            return .visitChildren
        }
        override func visitPost(_ node: ExtensionDeclSyntax) { names.removeLast() }

        override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
        override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
        override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
    }
#endif
