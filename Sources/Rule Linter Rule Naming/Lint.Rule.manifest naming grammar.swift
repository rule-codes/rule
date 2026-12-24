#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `manifest naming grammar` = Lint.Rule.`manifest naming grammar`(words: [])

        public static func `manifest naming grammar`(
            words: Swift::Set<Swift::String>,
            separators: Swift::Set<Swift::Character> = []
        ) -> Lint.Rule {
            let definition = Guidance.Rule<Lint.Place>.`manifest naming grammar`(addresses: separators.contains("."))
            return Lint.Rule(definition) { source in
                guard Lint.Rule.Scope.File.isManifest(source.path) else { return [] }
                return Lint.Syntax.collect(FunctionCallExprSyntax.self, in: source.tree)
                    .flatMap { call in namingManifestGrammarFindings(call, words: words, separators: separators) }
            }
        }
    }

    internal func namingManifestIsPackageName(
        _ name: Swift::String,
        separators: Swift::Set<Swift::Character>
    ) -> Swift::Bool {
        name.split(omittingEmptySubsequences: false, whereSeparator: separators.contains)
            .allSatisfy { namingManifestIsKebabSlug(Swift::String($0)) }
    }

    internal func namingManifestIsKebabSlug(_ name: Swift::String) -> Swift::Bool {
        guard !name.isEmpty else { return false }
        var previousWasHyphen = true
        for character in name {
            if character == "-" {
                if previousWasHyphen { return false }
                previousWasHyphen = true
                continue
            }
            guard character.isLowercase || character.isNumber else { return false }
            guard character.isASCII else { return false }
            previousWasHyphen = false
        }
        return !previousWasHyphen
    }

    internal func namingManifestCompoundWords(
        in name: Swift::String,
        words: Swift::Set<Swift::String>
    ) -> [Swift::String] {
        name.split(separator: " ").map(Swift::String.init).filter { namingWordIsCompound($0, words: words) }
    }

    private let namingManifestDeclaringFactories: Swift::Set<Swift::String> = [
        "library", "executable", "target", "testTarget", "executableTarget", "macro", "plugin",
        "systemLibrary",
    ]

    private let namingManifestTargetFactories: Swift::Set<Swift::String> = [
        "target", "testTarget", "executableTarget", "macro", "plugin", "systemLibrary",
    ]

    private func namingManifestIsInsideDependencies(_ node: Syntax) -> Swift::Bool {
        var current = node.parent
        while let candidate = current {
            if let labeled = candidate.as(LabeledExprSyntax.self), labeled.label?.text == "dependencies" {
                return true
            }
            current = candidate.parent
        }
        return false
    }

    private func namingManifestLiteralText(_ expression: ExprSyntax) -> (Swift::String, AbsolutePosition)? {
        guard let literal = expression.as(StringLiteralExprSyntax.self),
            literal.segments.count == 1,
            let segment = literal.segments.first?.as(StringSegmentSyntax.self)
        else { return nil }
        return (segment.content.text, literal.positionAfterSkippingLeadingTrivia)
    }

    private func namingManifestGrammarFindings(
        _ node: FunctionCallExprSyntax,
        words: Swift::Set<Swift::String>,
        separators: Swift::Set<Swift::Character>
    ) -> [Lint.Rule.Site] {
        var findings: [Lint.Rule.Site] = []
        if let reference = node.calledExpression.as(DeclReferenceExprSyntax.self),
            reference.baseName.text == "Package"
        {
            for argument in node.arguments where argument.label?.text == "name" {
                guard let (name, position) = namingManifestLiteralText(argument.expression) else { continue }
                if !namingManifestIsPackageName(name, separators: separators) {
                    findings.append(Lint.Rule.Site(at: position, case: "slug", ["name": name]))
                }
            }
            return findings
        }
        guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
            namingManifestDeclaringFactories.contains(member.declName.baseName.text),
            !namingManifestIsInsideDependencies(Syntax(node))
        else { return findings }
        var declaredName: Swift::String?
        for argument in node.arguments where argument.label?.text == "name" {
            guard let (name, position) = namingManifestLiteralText(argument.expression) else { continue }
            declaredName = name
            let compounds = namingManifestCompoundWords(in: name, words: words)
            if !compounds.isEmpty {
                findings.append(
                    Lint.Rule.Site(
                        at: position,
                        case: "concatenated",
                        [
                            "name": name,
                            "noun": "word\(compounds.count == 1 ? "" : "s")",
                            "words": compounds.map { "'\($0)'" }.joined(separator: ", "),
                        ]
                    )
                )
            }
        }
        if namingManifestTargetFactories.contains(member.declName.baseName.text), let name = declaredName {
            let despacedName = Swift::String(name.filter { $0 != " " })
            for argument in node.arguments where argument.label?.text == "path" {
                guard let (path, position) = namingManifestLiteralText(argument.expression) else { continue }
                guard
                    let segment = path.split(separator: "/", omittingEmptySubsequences: true).last
                        .map(Swift::String.init)
                else { continue }
                let despacedSegment = Swift::String(segment.filter { $0 != " " })
                if segment != name, despacedSegment == despacedName {
                    findings.append(Lint.Rule.Site(at: position, case: "path segment", ["name": name, "segment": segment]))
                }
            }
        }
        return findings
    }
#endif
