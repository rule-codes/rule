internal import File_System
public import Lint
internal import Linter_Rule_Scope
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `xcode package reference` = Lint.Rule(
        id: "xcode package reference",
        default: .warning,
        controls: [
            .init(
                id: "xcode package reference another checkout",
                source: "relativePath = \"../../rule-codes/sqlite\";\nrelativePath = ..;",
                path: "census-app/Census.xcodeproj/project.pbxproj",
                expectation: .findings(1)
            ),
            .init(
                id: "xcode package reference the leaf and its root",
                source: "relativePath = .;\nrelativePath = ..;",
                path: "census-app/Census.xcodeproj/project.pbxproj",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            let path = source.path.underlying
            if path.hasSuffix(".pbxproj") {
                return Lint.Rule.Observation(
                    findings: xcodePackageReferences(source.tree.description).map { reference in
                        manifestPackageRecord(
                            source,
                            severity: severity,
                            identifier: "xcode package reference",
                            message: xcodePackageReferenceMessage(reference, project: path)
                        )
                    },
                    coverage: .measured
                )
            }
            guard manifestIsRootPackageManifest(path), let root = Lint.Scope.File.root(of: source) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            var findings: [Diagnostic.Record] = []
            for project in xcodeProjects(under: root, relative: "") {
                guard let text = Lint.Scope.File.text(at: root + "/" + project + "/project.pbxproj") else { continue }
                for reference in xcodePackageReferences(text) {
                    findings.append(
                        manifestPackageRecord(
                            source,
                            severity: severity,
                            identifier: "xcode package reference",
                            message: xcodePackageReferenceMessage(reference, project: project)
                        )
                    )
                }
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

private func xcodePackageReferenceMessage(_ reference: Swift::String, project: Swift::String) -> Swift::String {
    "[xcode package reference]: an Xcode project references only the local packages beside it: `.`, its own leaf, and "
        + "`..`, its root. `\(project)` references `\(reference)`; take it as a dependency of the root's manifest."
}

private func xcodePackageReferences(_ text: Swift::String) -> [Swift::String] {
    text.split(separator: "\n").compactMap { line -> Swift::String? in
        let trimmed = line.drop { $0 == " " || $0 == "\t" }
        guard trimmed.hasPrefix("relativePath = ") else { return nil }
        var value = Swift::String(trimmed.dropFirst("relativePath = ".count))
        if value.hasSuffix(";") { value.removeLast() }
        if value.hasPrefix("\""), value.hasSuffix("\""), value.count >= 2 { value = Swift::String(value.dropFirst().dropLast()) }
        return value == "." || value == ".." || value == "./" || value == "../" ? nil : value
    }
}

private func xcodeProjects(under root: Swift::String, relative: Swift::String) -> [Swift::String] {
    let folder = relative.isEmpty ? root : root + "/" + relative
    let directory: File.Directory
    do { directory = try File.Directory(validating: folder) } catch { return [] }
    var projects: [Swift::String] = []
    for name in Lint.Scope.File.entries(in: directory) {
        let path = relative.isEmpty ? name : relative + "/" + name
        guard Lint.Scope.File.isDirectory(root + "/" + path) else { continue }
        if name.hasSuffix(".xcodeproj") {
            projects.append(path)
        } else if !Lint.Scope.File.skipped.contains(name), !name.hasPrefix("."), name != "Sources", name != "Tests" {
            projects += xcodeProjects(under: root, relative: path)
        }
    }
    return projects
}
