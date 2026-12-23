#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `unification typealias` = Lint.Rule(
            .`unification typealias`,
            repair: { source in namingUnificationTypealiasRepair(source) }
        ) { source in
            NamingUnificationTypealiasVisitor(index: source.index).sites(in: source.tree)
        }
    }

    internal struct NamingUnificationTypealiasVisitor {
        let index: Lint.Source.Index
    }

    extension NamingUnificationTypealiasVisitor {

        private func enclosingTypeName(of node: Syntax) -> Swift::String? {
            var current = node.parent
            while let candidate = current {
                if let decl = Lint.Scope.Declaration.implementation(candidate) { return Lint.Scope.Declaration.written(decl) }
                current = candidate.parent
            }
            return nil
        }

        private func conformsToProtocolDeclaredElsewhere(_ type: Swift::String) -> Swift::Bool {
            index.protocols(reachableFrom: type).contains { name in
                index.associatedTypes[name] == nil && !Self.standardWithoutAssociatedTypes.contains(name)
            }
        }

        private static let standardWithoutAssociatedTypes: Swift::Set<Swift::String> = [
            "Sendable", "SendableMetatype", "Equatable", "Hashable", "Comparable", "Codable", "Encodable", "Decodable",
            "Error", "CustomStringConvertible", "CustomDebugStringConvertible", "AnyObject", "Copyable", "Escapable",
            "BitwiseCopyable",
        ]

        private static func isLocal(_ syntax: Syntax) -> Swift::Bool {
            var current = syntax.parent
            while let candidate = current {
                if candidate.is(CodeBlockSyntax.self) || candidate.is(ClosureExprSyntax.self) { return true }
                if candidate.is(MemberBlockSyntax.self) || candidate.is(SourceFileSyntax.self) { return false }
                current = candidate.parent
            }
            return false
        }

        private static func isFileScope(_ syntax: Syntax) -> Swift::Bool {
            var current = syntax.parent
            while let candidate = current {
                if candidate.is(MemberBlockSyntax.self) || candidate.is(CodeBlockSyntax.self) { return false }
                if candidate.is(SourceFileSyntax.self) { return true }
                current = candidate.parent
            }
            return false
        }

        private static let elementNames: Set<Swift::String> = [
            "a",
            "animate",
            "animateMotion",
            "animateTransform",
            "circle",
            "clipPath",
            "defs",
            "desc",
            "discard",
            "ellipse",
            "feBlend",
            "feColorMatrix",
            "feComponentTransfer",
            "feComposite",
            "feConvolveMatrix",
            "feDiffuseLighting",
            "feDisplacementMap",
            "feDistantLight",
            "feDropShadow",
            "feFlood",
            "feFuncA",
            "feFuncB",
            "feFuncG",
            "feFuncR",
            "feGaussianBlur",
            "feImage",
            "feMerge",
            "feMergeNode",
            "feMorphology",
            "feOffset",
            "fePointLight",
            "feSpecularLighting",
            "feSpotLight",
            "feTile",
            "feTurbulence",
            "filter",
            "foreignObject",
            "g",
            "image",
            "line",
            "linearGradient",
            "marker",
            "mask",
            "metadata",
            "mpath",
            "path",
            "pattern",
            "polygon",
            "polyline",
            "radialGradient",
            "rect",
            "script",
            "set",
            "stop",
            "style",
            "svg",
            "switch",
            "symbol",
            "text",
            "textPath",
            "title",
            "tspan",
            "use",
            "view",
        ]

        private static let markupTagNames: Set<Swift::String> = [
            "a",
            "abbr",
            "address",
            "area",
            "article",
            "aside",
            "audio",
            "b",
            "base",
            "bdi",
            "bdo",
            "big",
            "blockquote",
            "body",
            "br",
            "button",
            "canvas",
            "caption",
            "center",
            "cite",
            "code",
            "col",
            "colgroup",
            "data",
            "datalist",
            "dd",
            "del",
            "details",
            "dfn",
            "dialog",
            "dir",
            "div",
            "dl",
            "dt",
            "em",
            "embed",
            "fieldset",
            "figcaption",
            "figure",
            "font",
            "footer",
            "form",
            "frame",
            "frameset",
            "h1",
            "h2",
            "h3",
            "h4",
            "h5",
            "h6",
            "head",
            "header",
            "hgroup",
            "hr",
            "html",
            "i",
            "iframe",
            "img",
            "input",
            "ins",
            "kbd",
            "label",
            "legend",
            "li",
            "link",
            "main",
            "map",
            "mark",
            "marquee",
            "menu",
            "meta",
            "meter",
            "nav",
            "nobr",
            "noembed",
            "noframes",
            "noscript",
            "object",
            "ol",
            "optgroup",
            "option",
            "output",
            "p",
            "param",
            "picture",
            "plaintext",
            "pre",
            "progress",
            "q",
            "rb",
            "rp",
            "rt",
            "rtc",
            "ruby",
            "s",
            "samp",
            "script",
            "search",
            "section",
            "select",
            "slot",
            "small",
            "source",
            "span",
            "strike",
            "strong",
            "style",
            "sub",
            "summary",
            "sup",
            "table",
            "tbody",
            "td",
            "template",
            "textarea",
            "tfoot",
            "th",
            "thead",
            "time",
            "title",
            "tr",
            "track",
            "tt",
            "u",
            "ul",
            "var",
            "video",
            "wbr",
        ]

        private static let bridgedModules: Swift::Set<Swift::String> = [
            "Swift", "Synchronization", "Dispatch", "Foundation",
        ]

        private func isElementOfItsMarkup(_ node: TypeAliasDeclSyntax) -> Swift::Bool {
            let name = Lint.Syntax.Identifier.unescaped(node.name.text)
            guard let owner = enclosingTypeName(of: Syntax(node)).map({ Swift::String($0.split(separator: ".").last ?? "") })
            else { return false }
            return (owner == "SVG" && Self.elementNames.contains(name)) || (owner == "HTML" && Self.markupTagNames.contains(name))
        }

        private static func isDesignation(_ leaf: Swift::String) -> Swift::Bool {
            let name = Lint.Syntax.Identifier.unescaped(leaf)
            return !name.isEmpty && name.allSatisfy(\.isNumber)
        }

        func reports(_ node: TypeAliasDeclSyntax) -> Swift::Bool {
            let lhsName = node.name.text
            guard let member = node.initializer.value.as(MemberTypeSyntax.self) else { return false }
            if member.genericArgumentClause != nil { return false }
            if node.modifiers.contains(where: {
                $0.name.tokenKind == .keyword(.private) || $0.name.tokenKind == .keyword(.fileprivate)
            }) || Self.isLocal(Syntax(node)) {
                return false
            }
            let rhsLeaf = member.name.text
            guard
                Lint.Syntax.Identifier.unescaped(rhsLeaf).lowercased()
                    != Lint.Syntax.Identifier.unescaped(lhsName).lowercased()
            else { return false }
            if let baseIdentifier = member.baseType.as(IdentifierTypeSyntax.self),
                Self.bridgedModules.contains(baseIdentifier.name.text)
            {
                return false
            }
            if Naming.isInsideConformingContext(Syntax(node)) { return false }
            if let owner = enclosingTypeName(of: Syntax(node)),
                index.witnesses(associatedType: lhsName, on: owner)
                    || conformsToProtocolDeclaredElsewhere(owner)
            {
                return false
            }
            if Naming.isProtocolSentinel(rhsLeaf) { return false }
            if Self.isDesignation(rhsLeaf), Self.isFileScope(Syntax(node)) { return false }
            if Self.elementNames.contains(Lint.Syntax.Identifier.unescaped(lhsName)), Self.isFileScope(Syntax(node)) {
                return false
            }
            return !isElementOfItsMarkup(node)
        }

        static func isInternalFileScope(_ node: TypeAliasDeclSyntax) -> Swift::Bool {
            isFileScope(Syntax(node))
                && !node.modifiers.contains(where: {
                    [.keyword(.public), .keyword(.package), .keyword(.open)].contains($0.name.tokenKind)
                })
        }

        func sites(in tree: SourceFileSyntax) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(TypeAliasDeclSyntax.self, in: tree, where: reports).map { Lint.Rule.Site($0.typealiasKeyword) }
        }
    }
#endif
