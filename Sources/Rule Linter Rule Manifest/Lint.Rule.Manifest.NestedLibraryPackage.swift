public import Lint

extension Lint.Rule {
    public static let `nested library package` = Lint.Rule(
        id: "nested library package",
        default: .warning,
        controls: [
            .init(
                id: "nested library package beside the root",
                source: "let package = Package(name: \"buffer\")",
                path: "Package.swift",
                expectation: .findings(1),
                packages: ["Benchmarks", "Tests/Fixtures/Valid"]
            ),
            .init(
                id: "nested library package fixtures under Tests",
                source: "let package = Package(name: \"buffer\")",
                path: "Package.swift",
                expectation: .clean,
                packages: ["Tests/Fixtures/Valid", "Tests/Buffer Tests/Fixtures/Empty"]
            ),
            .init(
                id: "nested library package a nested manifest",
                source: "let package = Package(name: \"Benchmarks\")",
                path: "Benchmarks/Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard manifestIsRootPackageManifest(source.path.underlying) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let nested = source.index.packages.filter { !$0.split(separator: "/").contains("Tests") }.sorted()
            return Lint.Rule.Observation(
                findings: nested.map { folder in
                    manifestPackageRecord(
                        source,
                        severity: severity,
                        identifier: "nested library package",
                        message: "[nested library package] [R3]: a library is one package; only a product's "
                            + "repository holds nested packages, its leaves. `\(folder)/Package.swift` is a second "
                            + "package; fold its targets into the library, move it under `Tests` as a fixture, or give "
                            + "it a repository of its own."
                    )
                },
                coverage: .measured
            )
        }
    )
}

internal func manifestPackageRecord(
    _ source: borrowing Lint.Source.Parsed,
    severity: Diagnostic.Severity,
    identifier: Swift::String,
    message: Swift::String
) -> Diagnostic.Record {
    Diagnostic.Record(
        location: Source.Location(fileID: source.file.name.id, filePath: source.file.name.path, line: 1, column: 1),
        severity: severity,
        identifier: identifier,
        message: message
    )
}
