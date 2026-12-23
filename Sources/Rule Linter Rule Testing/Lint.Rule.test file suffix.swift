#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `test file suffix` = Lint.Rule(.`test file suffix`) { source in
            if Manifest.isUpstream(source.index.license) { return [] }
            let components = source.path.underlying.split(separator: "/", omittingEmptySubsequences: true)
            guard components.contains("Tests") else { return [] }
            guard !components.contains(where: { $0.hasPrefix(".") }) else { return [] }
            guard
                let filename = components.last,
                filename.hasSuffix(".swift")
            else {
                return []
            }
            let basename = Swift::String(filename.dropLast(".swift".count))
            let hasExactlyOneSpaceBeforeTests =
                basename.hasSuffix(" Tests") && !basename.hasSuffix("  Tests")
            guard !hasExactlyOneSpaceBeforeTests else { return [] }
            guard let position = testingFileSuffixFirstDeclaration(in: source.tree) else { return [] }
            return [
                Lint.Rule.Site(
                    at: position,
                    case: "suffix",
                    ["file": basename, "renamed": testingFileSuffixRename(basename: basename)]
                )
            ]
        }
    }

    @usableFromInline
    internal func testingFileSuffixRename(basename: Swift::String) -> Swift::String {
        func trimmed(_ string: Swift::Substring) -> Swift::Substring {
            var slice = string
            while slice.last == " " { slice = slice.dropLast() }
            return slice
        }
        let base = trimmed(basename[...])
        guard base.hasSuffix("Tests") else { return "\(base) Tests" }
        let subject = trimmed(base.dropLast("Tests".count))
        guard !subject.isEmpty else { return "\(base) Tests" }
        return "\(subject) Tests"
    }

    internal func testingFileSuffixFirstDeclaration(in tree: some SyntaxProtocol) -> AbsolutePosition? {
        var first: AbsolutePosition?
        Lint.Syntax.walk(in: tree) { node in
            if first != nil { return .skipChildren }
            let isFunction = node.is(FunctionDeclSyntax.self)
            let isType = Lint.Scope.Declaration.nominal(node) != nil
            guard isFunction || isType,
                let attributes = node.asProtocol((any WithAttributesSyntax).self)?.attributes
            else { return .visitChildren }
            if testingFileSuffixHasAttribute(attributes, named: isFunction ? "Test" : "Suite") {
                first = node.positionAfterSkippingLeadingTrivia
                return .skipChildren
            }
            return isFunction ? .skipChildren : .visitChildren
        }
        return first
    }

    private func testingFileSuffixHasAttribute(
        _ attributes: AttributeListSyntax,
        named name: Swift::String
    ) -> Swift::Bool {
        attributes.contains { attribute in
            guard case .attribute(let a) = attribute else { return false }
            let attributeName = a.attributeName.trimmedDescription
            return attributeName == name || attributeName.hasSuffix(".\(name)")
        }
    }
#endif
