public import Rule_Model
import Standard_Library_Extensions
import SwiftParser
import SwiftSyntax

extension Rule.Rename {
    /// The renames no forwarder can carry: products, in the manifests that depend on them, and modules, where a
    /// source imports or qualifies them. A removed product maps to the product that replaces it.
    ///
    /// It is read from text, one rename a line: `product: <old> => <new>` or `module: <old> => <new>`. A blank
    /// line and a line that begins with `#` say nothing.
    public struct Map: Sendable, Hashable {
        public var products: [Swift.String: Swift.String]
        public var modules: [Swift.String: Swift.String]

        public init(products: [Swift.String: Swift.String] = [:], modules: [Swift.String: Swift.String] = [:]) {
            self.products = products
            self.modules = modules
        }
    }
}

extension Rule.Rename.Map {
    /// The map a text states, or the first line it cannot read.
    public init(parsing text: Swift.String) throws(Rule.Error) {
        self.init()
        for (index, raw) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let line = raw.trimmingPrefix(while: \.isWhitespace)
            if line.isEmpty || line.hasPrefix("#") { continue }
            guard let colon = line.firstIndex(of: ":"), let arrow = line.range(of: "=>") else {
                throw .configuration("line \(index + 1) is not `<kind>: <old> => <new>`: \(line)")
            }
            let kind = line[..<colon]
            let old = Swift.String(line[line.index(after: colon)..<arrow.lowerBound]).trimmed
            let new = Swift.String(line[arrow.upperBound...]).trimmed
            guard !old.isEmpty, !new.isEmpty else { throw .configuration("line \(index + 1) names no old or no new name") }
            switch kind {
            case "product": products[old] = new
            case "module": modules[old] = new
            default: throw .configuration("line \(index + 1): the kind is `product` or `module`, not `\(kind)`")
            }
        }
    }

    /// A manifest with every product dependency `.product(name: "<old>", …)` renamed, and a product
    /// dependency that the rename makes a second copy of in its list removed.
    public func manifest(_ text: Swift.String) -> Swift.String {
        guard !products.isEmpty else { return text }
        let tree = Parser.parse(source: text)
        var edits: [Rule.Rename.Edit] = []
        for call in tree.descendants(FunctionCallExprSyntax.self) {
            guard let member = call.calledExpression.as(MemberAccessExprSyntax.self), member.declName.baseName.text == "product",
                let name = call.arguments.first(where: { $0.label?.text == "name" }),
                let literal = name.expression.as(StringLiteralExprSyntax.self),
                let content = literal.representedLiteralValue,
                let new = products[content]
            else { continue }
            edits.append(
                .init(
                    start: literal.positionAfterSkippingLeadingTrivia.utf8Offset,
                    end: literal.endPositionBeforeTrailingTrivia.utf8Offset,
                    text: "\"\(new)\""
                )
            )
        }
        guard !edits.isEmpty else { return text }
        return Self.elements(in: Rule.Rename.Edit.applied(edits, to: text))
    }

    /// A source with every renamed module renamed where it is imported (`import Old`), selected (`Old::Name`),
    /// or qualifies a name (`Old.Name`, for a module whose name has an underscore, which no type of the fleet
    /// has), and an import that the rename makes a second copy of removed.
    public func source(_ text: Swift.String) -> Swift.String {
        guard !modules.isEmpty else { return text }
        let tree = Parser.parse(source: text)
        var edits: [Rule.Rename.Edit] = []
        for token in tree.tokens(viewMode: .sourceAccurate) {
            guard let new = modules[token.text] else { continue }
            let next = token.nextToken(viewMode: .sourceAccurate)
            let imported = token.parent?.is(ImportPathComponentSyntax.self) == true
                && token.parent?.previousToken(viewMode: .sourceAccurate)?.tokenKind != .period
            let selected = next?.tokenKind == .colonColon
            let qualified = next?.tokenKind == .period && token.text.contains("_")
                && token.previousToken(viewMode: .sourceAccurate)?.tokenKind != .period
            guard imported || selected || qualified else { continue }
            edits.append(
                .init(
                    start: token.positionAfterSkippingLeadingTrivia.utf8Offset,
                    end: token.endPositionBeforeTrailingTrivia.utf8Offset,
                    text: new
                )
            )
        }
        guard !edits.isEmpty else { return text }
        return Self.imports(in: Rule.Rename.Edit.applied(edits, to: text))
    }

    /// The source without a second copy of an import: the copy a rename that merges two modules makes. Of two
    /// imports of one module the one that states its access (`public import`) stays.
    static func imports(in text: Swift.String) -> Swift.String {
        let tree = Parser.parse(source: text)
        var kept: [Swift.String: CodeBlockItemSyntax] = [:]
        var edits: [Rule.Rename.Edit] = []
        for item in tree.statements {
            guard let declaration = item.item.as(ImportDeclSyntax.self), declaration.importKindSpecifier == nil else { continue }
            let module = declaration.path.trimmedDescription
            guard let earlier = kept[module] else {
                kept[module] = item
                continue
            }
            let stated = !declaration.modifiers.isEmpty
            let earlierStated = earlier.item.as(ImportDeclSyntax.self)?.modifiers.isEmpty == false
            let removed = stated && !earlierStated ? earlier : item
            if removed.id == earlier.id { kept[module] = item }
            edits.append(.init(start: removed.position.utf8Offset, end: removed.endPosition.utf8Offset, text: ""))
        }
        return Rule.Rename.Edit.applied(edits, to: text)
    }

    /// The manifest without a second copy of an element of an array literal: the copy a rename that merges two
    /// products makes.
    static func elements(in text: Swift.String) -> Swift.String {
        let tree = Parser.parse(source: text)
        var edits: [Rule.Rename.Edit] = []
        for array in tree.descendants(ArrayExprSyntax.self) {
            var seen: Swift.Set<Swift.String> = []
            for element in array.elements where !seen.insert(element.expression.trimmedDescription).inserted {
                edits.append(.init(start: element.position.utf8Offset, end: element.endPosition.utf8Offset, text: ""))
            }
        }
        return Rule.Rename.Edit.applied(edits, to: text)
    }
}

extension SyntaxProtocol {
    /// Every node of a kind below this one, in source order.
    fileprivate func descendants<Node: SyntaxProtocol>(_ kind: Node.Type) -> [Node] {
        var found: [Node] = []
        for child in children(viewMode: .sourceAccurate) {
            if let node = child.as(Node.self) { found.append(node) }
            found.append(contentsOf: child.descendants(kind))
        }
        return found
    }
}

extension Swift.String {
    fileprivate var trimmed: Swift.String {
        Swift.String(trimmingPrefix(while: \.isWhitespace).reversed().drop(while: \.isWhitespace).reversed())
    }
}
