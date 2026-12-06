internal import Rule_Linter_Rule_Manifest
internal import Rule_Model
internal import Lint
internal import Package
internal import SwiftSyntax

/// Whether `declaration` is at the path `repository`'s name claims, read whole from its first component:
/// `swift-ietf-rfc-3986` claims `IETF.RFC.3986`, `swift-iso-9945` claims `ISO.9945`, and the vendor form
/// `openai-com-chat-completions` claims `OpenAI.Chat.Completions`. A publisher and a document that share a name
/// say it once: `jsonfeed-org-json-feed` claims `JSONFeed`.
///
/// A composition named for a publisher or a document claims what it declares under the namespace it extends
/// (organization page; Issues#125): `html`'s ``WHATWG.HTML.Element``, and `lettermint`'s `Lettermint.Sender` when
/// `extendsStandard`, because the package imports that publisher's standards module (`Lettermint_Co_API`). A
/// composition named for a concept, `uri`, still declares `URI` itself.
///
/// A package whose first word is the agent noun of a root, as `linter` is of `Lint`, claims that root followed by
/// the rest of its name: `linter-rule` claims `Lint.Rule`. The root's own package declares that path, so a
/// declaration at it or nested below it is the claim.
internal func architectureClaims(
    _ declaration: ManifestSourceFacts.Declaration,
    repository: Rule.Repository.Coordinate,
    extendsStandard: Swift::Bool = false
) -> Swift::Bool {
    let name = Package.Name(_unchecked: repository.name)
    if Package.Concept(type: declaration.path) == manifestConcept(of: name) { return true }
    if extendsStandard, repository.layer == .compositions,
        (1..<declaration.path.count).contains(where: { end in
            Package.Concept(type: declaration.path[..<end]) == manifestConcept(of: name)
        })
    {
        return true
    }
    if architectureCompositionNamespace(Swift::Array(declaration.path.dropLast()), repository: repository) {
        return true
    }
    let words = architectureClaimWords(of: name)
    guard words.count >= 2, declaration.path.count >= 2, let root = declaration.path.first,
        words[0] == Package.Concept(type: [root]).text + "er"
    else { return false }
    let rest = words.dropFirst().joined()
    return (2...declaration.path.count).contains { end in
        Package.Concept(type: declaration.path[1..<end]).text == rest
    }
}

/// The words of the path a package's name claims: the vendor form leaves out the publisher's domain ending.
/// Whether `modules` holds a standards module of the publisher or document `repository` is named for: its name
/// starts with the package's and goes on, as `Lettermint_Co_API` does for `lettermint`.
internal func architectureImportsItsStandard(
    _ modules: some Swift::Sequence<Swift::String>,
    repository: Rule.Repository.Coordinate
) -> Swift::Bool {
    let key = manifestConcept(of: Package.Name(_unchecked: repository.name)).text
    return modules.contains { module in
        let text = Swift::String(module.lowercased().filter { $0.isLetter || $0.isNumber })
        return text.count > key.count && text.hasPrefix(key)
    }
}

internal func architectureClaimWords(of name: Package.Name) -> [Swift::String] {
    guard let vendor = ManifestVendor(name) else { return architecturePackageWords(of: name) }
    return vendor.claim
}

internal func architectureClaimedPathOwnerControls(
    in repository: Rule.Repository.Coordinate?
) -> [Lint.Rule.Control] {
    let name = repository?.name ?? "swift-package"
    let root = "/workspace/\(name)"
    let words = architectureClaimWords(of: Package.Name(_unchecked: name))
    let owner = words.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined()
    let target = words.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    guard let repository, (repository.layer ?? .control) != .control else {
        return [
            .init(
                id: "claimed path owner outside the layers",
                source: "public enum Zebra {}",
                path: "\(root)/Sources/\(target)/Zebra.swift",
                expectation: .clean,
                applicability: .inapplicable
            )
        ]
    }
    let zebra = manifestConcept(of: Package.Name(_unchecked: repository.name)).text == "zebra"
    return [
        .init(
            id: "claimed path owner none at the claimed path",
            source: "public enum Zebra {}",
            path: "\(root)/Sources/\(target)/Zebra.swift",
            expectation: zebra ? .clean : .findings(1)
        ),
        .init(
            id: "claimed path owner owns its path",
            source: "public enum \(owner) {}\npublic enum Zebra {}",
            path: "\(root)/Sources/\(target)/\(owner).swift",
            expectation: .clean
        ),
        .init(
            id: "claimed path owner no public declaration",
            source: "enum Zebra {}",
            path: "\(root)/Sources/\(target)/Zebra.swift",
            expectation: .clean
        ),
        .init(
            id: "claimed path owner tests",
            source: "public enum Zebra {}",
            path: "\(root)/Tests/\(target) Tests/Zebra.swift",
            expectation: .clean,
            applicability: .inapplicable
        ),
    ]
}
