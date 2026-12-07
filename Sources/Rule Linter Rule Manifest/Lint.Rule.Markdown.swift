internal import Rule_Model
public import Lint

extension Lint.Rule {
    public static let `markdown file` = Lint.Rule(
        id: "markdown file",
        default: .warning,
        controls: [
            .init(
                id: "markdown file readme only",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .clean,
                documents: ["README.md"]
            ),
            .init(
                id: "markdown file others",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(4),
                documents: ["README.md", "Docs/Diagnostics.md", "CLAUDE.md", "CHANGELOG.md", "Sources/Core/README.md"]
            ),
            .init(
                id: "markdown file admitted",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .clean,
                documents: [
                    "README.md", "LICENSE.md", "LICENSE-COMMERCIAL.md", "NOTICE.md", "Sources/Core/Core.docc/Core.md",
                    "Tests/Core Tests/Fixtures/valid/MANIFEST.md", "example-app/README.md",
                    "example-app/Tests/App Tests/Fixtures/page.md",
                ],
                packages: ["example-app"]
            ),
            .init(
                id: "markdown file nested package",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(2),
                documents: ["README.md", "example-app/README.md", "example-app/Notes.md", "example-film/README.md"],
                packages: ["example-app"]
            ),
            .init(
                id: "markdown file source",
                source: "struct Value {}",
                path: "Sources/Core/Value.swift",
                expectation: .clean,
                applicability: .inapplicable,
                documents: ["Docs/Diagnostics.md"]
            ),
            .init(
                id: "markdown file nested manifest",
                source: "let package = Package(name: \"Runner\")",
                path: "Runner/Package.swift",
                expectation: .clean,
                applicability: .inapplicable,
                documents: ["Runner/Notes.md"]
            ),
        ],
        observe: { source, severity in
            guard manifestIsRootPackageManifest(source.path.underlying) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let findings = Rule_Model::Rule.Markdown.stray(source.index.documents, packages: source.index.packages).map { document in
                Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: 1,
                        column: 1
                    ),
                    severity: severity,
                    identifier: "markdown file",
                    message: Rule_Model::Rule.Markdown.message(document)
                )
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}
