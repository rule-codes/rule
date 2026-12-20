public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `manifest naming grammar` = Lint.Rule.`manifest naming grammar`(words: [])

    public static func `manifest naming grammar`(
        words: Swift::Set<Swift::String>,
        separators: Swift::Set<Swift::Character> = []
    ) -> Lint.Rule {
        Lint.Rule(
            id: "manifest naming grammar",
            default: .warning,
            controls: [
                .init(
                    id: "manifest naming grammar package named for an address",
                    source: "let package = Package(name: \"nl.example.org\")",
                    path: "Package.swift",
                    expectation: separators.contains(".") ? .clean : .findings(1)
                ),
                .init(
                    id: "manifest naming grammar empty label",
                    source: "let package = Package(name: \"example..org\")",
                    path: "Package.swift",
                    expectation: .findings(1)
                ),
                .init(
                    id: "manifest naming grammar concatenated target",
                    source: "let package = Package(name: \"swift-example\", "
                        + "targets: [.executableTarget(name: \"RuleArchitectureCLI\")] )",
                    path: "Package.swift",
                    expectation: .findings(1)
                ),
                .init(
                    id: "manifest naming grammar spaced target",
                    source: "let package = Package(name: \"swift-example\", "
                        + "targets: [.executableTarget(name: \"Rule Architecture CLI\")] )",
                    path: "Package.swift",
                    expectation: .clean
                ),
                .init(
                    id: "manifest naming grammar reported once at the declaration",
                    source: "let package = Package(name: \"swift-example\", targets: ["
                        + ".target(name: \"QueueDoubleEnded\"), "
                        + ".target(name: \"Consumer\", dependencies: [.target(name: \"QueueDoubleEnded\")]), "
                        + ".testTarget(name: \"Consumer Tests\", dependencies: [.target(name: \"QueueDoubleEnded\")])])",
                    path: "Package.swift",
                    expectation: .findings(1)
                ),
                .init(
                    id: "manifest naming grammar upstream product",
                    source: "let package = Package(name: \"swift-example\", "
                        + "targets: [.target(name: \"Consumer\", dependencies: "
                        + "[.product(name: \"OrderedCollections\", package: \"swift-collections\")])])",
                    path: "Package.swift",
                    expectation: .clean
                ),
            ],
            observe: Lint.Rule.measured { source, severity in
                guard namingIsPackageManifest(source.file.name.path) else { return [] }
                return Lint.Syntax.collect(FunctionCallExprSyntax.self, in: source.tree)
                    .flatMap { call in namingManifestGrammarFindings(call, words: words, separators: separators) }
                    .map { finding in
                        Lint.Scope.record(
                            at: finding.position,
                            in: source,
                            severity: severity,
                            identifier: "manifest naming grammar",
                            message: finding.message
                        )
                    }
            }
        )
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

@usableFromInline
internal func namingManifestGrammarSlugMessage(_ name: Swift::String) -> Swift::String {
    "[manifest naming grammar]: package name '\(name)' is not a kebab-case "
        + "slug — the package name must match `[a-z0-9]+(-[a-z0-9]+)*` "
        + "(e.g. `rule-application`)"
}

@usableFromInline
internal func namingManifestGrammarNameMessage(
    _ name: Swift::String,
    words: [Swift::String]
) -> Swift::String {
    "[manifest naming grammar]: declared name '\(name)' contains "
        + "concatenated word\(words.count == 1 ? "" : "s") "
        + words.map { "'\($0)'" }.joined(separator: ", ")
        + " — product and target names use the spaced Nest.Name form "
        + "(e.g. `Rule Architecture CLI`, not `RuleArchitectureCLI`)"
}

@usableFromInline
internal func namingManifestGrammarPathMessage(
    name: Swift::String,
    segment: Swift::String
) -> Swift::String {
    "[manifest naming grammar]: target '\(name)' declares path segment "
        + "'\(segment)', which differs from the target name only by "
        + "spacing — the directory name must correspond exactly to the "
        + "declared spaced target name"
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
) -> [(position: AbsolutePosition, message: Swift::String)] {
    var findings: [(position: AbsolutePosition, message: Swift::String)] = []
    if let reference = node.calledExpression.as(DeclReferenceExprSyntax.self),
        reference.baseName.text == "Package"
    {
        for argument in node.arguments where argument.label?.text == "name" {
            guard let (name, position) = namingManifestLiteralText(argument.expression) else { continue }
            if !namingManifestIsPackageName(name, separators: separators) {
                findings.append((position, namingManifestGrammarSlugMessage(name)))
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
            findings.append((position, namingManifestGrammarNameMessage(name, words: compounds)))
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
                findings.append((position, namingManifestGrammarPathMessage(name: name, segment: segment)))
            }
        }
    }
    return findings
}
