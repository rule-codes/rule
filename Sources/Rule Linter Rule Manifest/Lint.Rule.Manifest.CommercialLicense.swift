public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// The rule for a repository that is public (`public`) or not: one whose `.github/metadata.yaml` states
    /// `visibility: private` holds no licence file, and the rule reads nothing there (rule-codes/rule#47).
    public static func `commercial license`(public published: Swift::Bool) -> Lint.Rule {
        guard !published else { return .`commercial license` }
        return Lint.Rule.`commercial license`.unpublished(control: "commercial license private repository")
    }

    public static let `commercial license` = Lint.Rule(
        id: "commercial license",
        default: .warning,
        controls: [
            .init(
                id: "commercial license present",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .clean,
                license: .text(agpl),
                documents: ["README.md", "LICENSE.md", "LICENSE-COMMERCIAL.md"]
            ),
            .init(
                id: "commercial license missing",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(1),
                license: .text(agpl),
                documents: ["README.md", "LICENSE.md"]
            ),
            .init(
                id: "commercial license in a nested folder",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(1),
                license: .text(agpl),
                documents: ["README.md", "LICENSE.md", "Docs/LICENSE-COMMERCIAL.md"]
            ),
            .init(
                id: "commercial license unread",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "commercial license nested manifest",
                source: "let package = Package(name: \"Runner\")",
                path: "Runner/Package.swift",
                expectation: .clean,
                applicability: .inapplicable,
                license: .absent
            ),
        ],
        observe: { source, severity in
            guard manifestIsRootPackageManifest(source.path.underlying), source.index.license != .unread
            else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            guard !source.index.documents.contains(Lint.Rule.Markdown.commercialLicense) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured)
            }
            let finding = Diagnostic.Record(
                location: Source.Location(
                    fileID: source.file.name.id,
                    filePath: source.file.name.path,
                    line: 1,
                    column: 1
                ),
                severity: severity,
                identifier: "commercial license",
                message: "[commercial license]: every package carries the commercial licence beside the AGPL, in "
                    + "`LICENSE-COMMERCIAL.md` at its root; the package has none. Copy the file from any package of "
                    + "rule-codes."
            )
            return Lint.Rule.Observation(findings: [finding], coverage: .measured)
        }
    )
}
