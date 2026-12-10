public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `repository name` = Lint.Rule(
        id: "repository name",
        default: .warning,
        controls: [
            .init(
                id: "repository name plural and a language",
                source: "let package = Package(name: \"swift-sockets\")",
                path: "Package.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "repository name singular",
                source: "let package = Package(name: \"socket\")",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "repository name a framework's extensions",
                source: "let package = Package(name: \"standard-library-extensions\")",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "repository name words that end in s",
                source: "let package = Package(name: \"acoustics-analysis\")",
                path: "Package.swift",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "repository name") { graph in
                guard manifestIsRootPackageManifest(source.path.underlying), let name = graph.name,
                    let position = graph.namePosition, !name.contains(".")
                else { return nil }
                let statement =
                    "[repository name]: a repository is named for its concept in the singular, and names no "
                    + "programming language."
                let words = name.lowercased().split(separator: "-").map(Swift::String.init)
                var findings: [(position: AbsolutePosition, message: Swift::String)] = []
                if let last = words.last, repositoryNameIsPlural(last), !(last == "extensions" && words.count > 1) {
                    findings.append((position, statement + " `\(name)` ends in the plural `\(last)`; name the one thing."))
                }
                if let language = words.first(where: { repositoryNameLanguages.contains($0) }) {
                    findings.append((position, statement + " `\(name)` names the language `\(language)`; leave it out."))
                }
                return findings
            }
        }
    )
}

private let repositoryNameLanguages: Swift::Set<Swift::String> = [
    "swift", "c", "cpp", "objc", "js", "javascript", "typescript", "python", "rust", "go", "kotlin", "java",
]

private func repositoryNameIsPlural(_ word: Swift::String) -> Swift::Bool {
    guard word.count > 2, word.hasSuffix("s") else { return false }
    return !["ss", "us", "is", "ics", "ys", "ous"].contains { word.hasSuffix($0) }
}
