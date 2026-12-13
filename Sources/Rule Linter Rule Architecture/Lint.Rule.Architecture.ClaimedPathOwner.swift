internal import Lint
internal import Package
internal import Rule
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

internal func architectureClaims(
    _ declaration: Manifest.Facts.Declaration,
    repository: Rule.Repository.Coordinate,
    extendsStandard: Swift::Bool = false
) -> Swift::Bool {
    let name = Package.Name(_unchecked: repository.name)
    if Package.Concept(type: declaration.path) == Manifest.concept(of: name) { return true }
    if extendsStandard, repository.kind == .composition,
        (1..<declaration.path.count).contains(where: { end in
            Package.Concept(type: declaration.path[..<end]) == Manifest.concept(of: name)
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

internal func architectureImportsItsStandard(
    _ modules: some Swift::Sequence<Swift::String>,
    repository: Rule.Repository.Coordinate
) -> Swift::Bool {
    let key = Manifest.concept(of: Package.Name(_unchecked: repository.name)).text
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
    guard let repository, (repository.kind ?? .control) != .control else {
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
    let zebra = Manifest.concept(of: Package.Name(_unchecked: repository.name)).text == "zebra"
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

internal func architecturePackageWords(of name: Package.Name) -> [Swift::String] {
    let words = name.underlying.split(separator: "-").map { Package.Concept(type: [$0]).text }
    return words.joined() == Package.Concept(name).text ? words : Swift::Array(words.dropFirst())
}

internal func architectureCompositionNamespace(
    _ path: [Swift::String],
    repository: Rule::Rule.Repository.Coordinate
) -> Swift::Bool {
    guard repository.kind == .composition, path.count >= 2 else { return false }
    let packageKey = Package.Concept(Package.Name(_unchecked: repository.name)).text
    for start in 1..<path.count {
        for end in (start + 1)...path.count where Package.Concept(type: path[start..<end]).text == packageKey {
            return true
        }
    }
    return false
}
