#if Command
    package import Rule
    import Standard_Library_Extensions
    import SwiftParser
    import SwiftSyntax
    internal import Package

    extension Rule.Rename {
        package struct Map: Sendable, Hashable {
            package var products: [Swift.String: Swift.String]
            package var modules: [Swift.String: Swift.String]
            package var traits: [Swift.String: [Swift.String: Swift.String]]
            package private(set) var refused: [Swift.String] = []

            package init(
                products: [Swift.String: Swift.String] = [:],
                modules: [Swift.String: Swift.String] = [:],
                traits: [Swift.String: [Swift.String: Swift.String]] = [:]
            ) {
                self.products = products
                self.modules = modules
                self.traits = traits
            }
        }
    }

    extension Rule.Rename.Map {
        package init(parsing text: Swift.String) throws(Rule.Error) {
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

                case "module":
                    guard !new.contains(".") else {
                        refused.append("line \(index + 1): `\(new)` is no module name: \(line)")
                        continue
                    }
                    modules[old] = new

                case "trait":
                    let words = old.split(separator: " ", maxSplits: 1).map(Swift.String.init)
                    guard words.count == 2 else {
                        throw .configuration("line \(index + 1): a trait line is `trait: <package> <old> => <new>`")
                    }
                    traits[words[0], default: [:]][words[1].trimmed] = new

                default: refused.append("line \(index + 1): the kind is `product`, `module` or `trait`, not `\(kind)`")
                }
            }
        }

        package func owned(by manifest: Swift.String) -> Swift.Set<Swift.String> {
            let kinds: Swift.Set = ["target", "executableTarget", "testTarget", "macro", "systemLibrary", "binaryTarget", "plugin"]
            var owned: Swift.Set<Swift.String> = []
            for call in Parser.parse(source: manifest).descendants(FunctionCallExprSyntax.self) {
                guard let member = call.calledExpression.as(MemberAccessExprSyntax.self),
                    kinds.contains(member.declName.baseName.text),
                    let name = call.arguments.first(where: { $0.label?.text == "name" })?.expression.as(StringLiteralExprSyntax.self)?
                        .representedLiteralValue
                else { continue }
                let module = Package::Package.Module(of: name).name
                if modules[module] != nil { owned.insert(module) }
            }
            return owned
        }

        package func manifest(_ text: Swift.String) -> Swift.String {
            guard !products.isEmpty || !traits.isEmpty else { return text }
            let tree = Parser.parse(source: text)
            var edits: [Rule.Rename.Edit] = []
            for call in tree.descendants(FunctionCallExprSyntax.self) {
                if let member = call.calledExpression.as(MemberAccessExprSyntax.self), member.declName.baseName.text == "package",
                    let place = call.arguments.first(where: { $0.label?.text == "url" || $0.label?.text == "path" }),
                    let location = place.expression.as(StringLiteralExprSyntax.self)?.representedLiteralValue,
                    let renamed = traits[Self.identity(of: location)],
                    let list = call.arguments.first(where: { $0.label?.text == "traits" })?.expression.as(ArrayExprSyntax.self)
                {
                    for element in list.elements {
                        let conditional = element.expression.as(FunctionCallExprSyntax.self).flatMap { trait in
                            trait.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "trait"
                                ? trait.arguments.first(where: { $0.label?.text == "name" })?.expression.as(StringLiteralExprSyntax.self)
                                : nil
                        }
                        guard let literal = element.expression.as(StringLiteralExprSyntax.self) ?? conditional,
                            let content = literal.representedLiteralValue, let new = renamed[content]
                        else { continue }
                        edits.append(
                            .init(
                                start: literal.positionAfterSkippingLeadingTrivia.utf8Offset,
                                end: literal.endPositionBeforeTrailingTrivia.utf8Offset,
                                text: "\"\(new)\""
                            )
                        )
                    }
                    continue
                }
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

        static func identity(of location: Swift.String) -> Swift.String {
            var last = location.split(separator: "/").last.map(Swift.String.init) ?? location
            if last.hasSuffix(".git") { last.removeLast(4) }
            return last.lowercased()
        }

        package func source(_ text: Swift.String) -> Swift.String {
            guard !modules.isEmpty else { return text }
            let tree = Parser.parse(source: text)
            var edits: [Rule.Rename.Edit] = []
            var taken: Swift.Set<Swift.String> = []
            for token in tree.tokens(viewMode: .sourceAccurate) {
                guard let new = modules[token.text] else { continue }
                let next = token.nextToken(viewMode: .sourceAccurate)
                let imported =
                    token.parent?.is(ImportPathComponentSyntax.self) == true
                    && token.parent?.previousToken(viewMode: .sourceAccurate)?.tokenKind != .period
                let selected = next?.tokenKind == .colonColon
                let qualified =
                    next?.tokenKind == .period && token.text.contains("_")
                    && token.previousToken(viewMode: .sourceAccurate)?.tokenKind != .period
                guard imported || selected || qualified else { continue }
                if imported { taken.insert(new) }
                edits.append(
                    .init(
                        start: token.positionAfterSkippingLeadingTrivia.utf8Offset,
                        end: token.endPositionBeforeTrailingTrivia.utf8Offset,
                        text: new
                    )
                )
            }
            guard !edits.isEmpty else { return text }
            return Self.imports(in: Rule.Rename.Edit.applied(edits, to: text), of: taken)
        }

        static func imports(in text: Swift.String, of modules: Swift.Set<Swift.String>) -> Swift.String {
            let tree = Parser.parse(source: text)
            var kept: [Swift.String: CodeBlockItemSyntax] = [:]
            var edits: [Rule.Rename.Edit] = []
            for item in tree.statements {
                guard let declaration = item.item.as(ImportDeclSyntax.self), declaration.importKindSpecifier == nil else { continue }
                let module = declaration.path.trimmedDescription
                guard modules.contains(module) else { continue }
                guard let earlier = kept[module] else {
                    kept[module] = item
                    continue
                }
                let stated = !declaration.modifiers.isEmpty
                let earlierStated = earlier.item.as(ImportDeclSyntax.self)?.modifiers.isEmpty == false
                let removed = stated && !earlierStated ? earlier : item
                if removed.id == earlier.id { kept[module] = item }
                let first = removed.position.utf8Offset == 0
                let start = first ? removed.positionAfterSkippingLeadingTrivia : removed.position
                var end = removed.endPosition.utf8Offset
                if first, text.utf8.dropFirst(end).first == Swift.UInt8(ascii: "\n") { end += 1 }
                edits.append(.init(start: start.utf8Offset, end: end, text: ""))
            }
            return Rule.Rename.Edit.applied(edits, to: text)
        }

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
#endif
