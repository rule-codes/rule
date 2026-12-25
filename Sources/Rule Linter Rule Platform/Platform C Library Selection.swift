#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax
    internal import Package

    internal struct `Platform C Library Selection` {
        internal let node: IfConfigDeclSyntax
        internal let branch: IfConfigClauseSyntax
        internal let module: Swift::String
        internal let imports: Swift::Bool
    }

    extension `Platform C Library Selection` {
        internal static let modules: Swift::Set<Swift::String> = ["Darwin", "Glibc", "Musl", "Bionic", "Android"]

        internal static func found(in tree: SourceFileSyntax) -> [Self] {
            Lint.Syntax.collect(IfConfigDeclSyntax.self, in: tree).compactMap(Self.init(_:))
        }

        private init?(_ node: IfConfigDeclSyntax) {
            var branches: [(module: Swift::String, clause: IfConfigClauseSyntax, tokens: [Swift::String])] = []
            for clause in node.clauses {
                guard let condition = clause.condition else {
                    guard Self.refuses(clause) else { return nil }
                    continue
                }
                guard let module = Self.module(of: condition) else { return nil }
                branches.append((module, clause, Self.tokens(of: clause, module: module)))
            }
            guard branches.count > 1, let first = branches.first,
                branches.allSatisfy({ $0.tokens == first.tokens })
            else { return nil }

            let imported = Self.imports(of: first.clause)
            guard !imported.contains(where: Self.exports) else { return nil }
            let imports = imported.count == 1 && Self.count(of: first.clause) == 1
            guard imports || Self.whole(Swift::Set(branches.map(\.module)), around: node) else { return nil }
            self.init(node: node, branch: first.clause, module: first.module, imports: imports)
        }
    }

    extension `Platform C Library Selection` {
        private static func module(of condition: ExprSyntax) -> Swift::String? {
            guard let call = condition.as(FunctionCallExprSyntax.self),
                call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == "canImport",
                call.arguments.count == 1,
                let module = call.arguments.first?.expression.as(DeclReferenceExprSyntax.self)?.baseName.text,
                modules.contains(module)
            else { return nil }
            return module
        }

        private static func tokens(of clause: IfConfigClauseSyntax, module: Swift::String) -> [Swift::String] {
            guard let elements = clause.elements else { return [] }
            return elements.tokens(viewMode: .sourceAccurate).map { $0.text == module ? "" : $0.text }
        }

        private static func refuses(_ clause: IfConfigClauseSyntax) -> Swift::Bool {
            guard case .statements(let items)? = clause.elements, items.count == 1,
                let macro = items.first?.item.as(MacroExpansionExprSyntax.self)?.macroName.text
                    ?? items.first?.item.as(MacroExpansionDeclSyntax.self)?.macroName.text
            else { return false }
            return macro == "error"
        }

        private static func count(of clause: IfConfigClauseSyntax) -> Swift::Int {
            guard case .statements(let items)? = clause.elements else { return 0 }
            return items.count
        }

        private static func imports(of clause: IfConfigClauseSyntax) -> [ImportDeclSyntax] {
            guard case .statements(let items)? = clause.elements else { return [] }
            return items.compactMap { $0.item.as(ImportDeclSyntax.self) }
        }

        private static func exports(_ declaration: ImportDeclSyntax) -> Swift::Bool {
            declaration.attributes.contains { attribute in
                attribute.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "_exported"
            }
        }

        private static func whole(_ modules: Swift::Set<Swift::String>, around node: IfConfigDeclSyntax) -> Swift::Bool {
            guard modules.isSuperset(of: ["Glibc", "Musl"]) else { return false }
            if modules.contains("Darwin") { return true }
            var current = node.parent
            while let candidate = current {
                if let condition = candidate.as(IfConfigClauseSyntax.self)?.condition, platformSystem(of: condition) == "Linux" {
                    return true
                }
                current = candidate.parent
            }
            return false
        }
    }

    extension `Platform C Library Selection` {
        internal static let suffix = " C Library"

        internal static func library(of source: borrowing Lint.Source.Parsed) -> Swift::String? {
            guard let path = try? Path::Path(validating: ManifestPackageSources.relative(source)) else { return nil }
            return ManifestPackageSources.of(source).flatMap { library(at: path, in: $0.graph) }
        }

        internal static func library(at path: Path::Path, in graph: Manifest.Graph) -> Swift::String? {
            let target = graph.targets.filter { path.portable.hasPrefix($0.directory + "/") }.max { $0.directory.count < $1.directory.count }
            for edge in target?.edges ?? [] {
                let name =
                    switch edge.reference {
                    case .target(let name): name
                    case .product(let name, package: _): name
                    }
                if name.hasSuffix(suffix) { return Package::Package.Module(of: name).name }
            }
            return nil
        }

        internal static func repaired(_ tree: SourceFileSyntax, library: Swift::String) -> Swift::String? {
            let selections = found(in: tree).sorted { $0.node.position < $1.node.position }
            var imported = Lint.Syntax.collect(ImportDeclSyntax.self, in: tree).contains { $0.path.trimmedDescription == library }
            guard !selections.isEmpty, imported || selections.contains(where: \.imports) else { return nil }

            var bytes = Swift::Array(tree.description.utf8)
            var edits: [(range: Swift::Range<Swift::Int>, text: Swift::String)] = []
            for selection in selections {
                let start = selection.node.positionAfterSkippingLeadingTrivia.utf8Offset
                let end = selection.node.endPositionBeforeTrailingTrivia.utf8Offset
                if let last = edits.last, start < last.range.upperBound { continue }
                let text = selection.imports && imported ? "" : selection.text(library: library)
                imported = imported || selection.imports
                edits.append((start..<end, text))
            }
            for edit in edits.reversed() { bytes.replaceSubrange(edit.range, with: Swift::Array(edit.text.utf8)) }
            return Swift::String(decoding: bytes, as: Swift::UTF8.self)
        }

        private func text(library: Swift::String) -> Swift::String {
            guard let elements = branch.elements else { return "" }
            var text = ""
            for token in elements.tokens(viewMode: .sourceAccurate) {
                text += token.leadingTrivia.description + (token.text == module ? library : token.text) + token.trailingTrivia.description
            }
            return Swift::String(text.drop { $0.isWhitespace })
        }
    }
#endif
