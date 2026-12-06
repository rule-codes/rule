internal import Rule_Linter_Rule_Manifest
internal import Rule_Model
internal import Lint
internal import Package
internal import SwiftSyntax

/// Whether `declaration` is at the path `repository`'s name claims, read whole from its first component:
/// `swift-ietf-rfc-3986` claims `IETF.RFC.3986`, `swift-iso-9945` claims `ISO.9945`, and the vendor form
/// `openai-com-chat-completions` claims `OpenAI.Chat.Completions`. A publisher and a document that share a name
/// say it once: `jsonfeed-org-json-feed` claims `JSONFeed`.
internal func architectureClaims(
    _ declaration: ManifestSourceFacts.Declaration,
    repository: Rule.Repository.Coordinate
) -> Swift::Bool {
    Package.Concept(type: declaration.path) == manifestConcept(of: Package.Name(_unchecked: repository.name))
}

/// The words of the path a package's name claims: the vendor form leaves out the publisher's domain ending.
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
