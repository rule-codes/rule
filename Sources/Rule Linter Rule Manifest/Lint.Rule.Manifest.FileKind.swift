internal import File_System
public import Lint
internal import Linter_Rule_Scope

extension Lint.Rule {
    public static let `file kind` = Lint.Rule(
        id: "file kind",
        default: .warning,
        controls: [
            .init(
                id: "file kind scripts and stray c",
                source: "let package = Package(name: \"buffer\")",
                path: "Package.swift",
                expectation: .findings(3),
                documents: ["Scripts/release.sh", "Makefile", "Sources/Buffer/buffer.c", "README.md"]
            ),
            .init(
                id: "file kind swift and shims",
                source: "let package = Package(name: \"buffer\")",
                path: "Package.swift",
                expectation: .clean,
                documents: ["README.md", "Sources/Buffer Shims/include/shim.h", "Sources/Buffer Shims/shim.c"]
            ),
        ],
        observe: { source, severity in
            guard manifestIsRootPackageManifest(source.path.underlying) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let files =
                Lint.Scope.File.root(of: source).map { fileKindFiles(under: $0, relative: "") }
                ?? source.index.documents.sorted()
            return Lint.Rule.Observation(
                findings: files.compactMap { file -> Diagnostic.Record? in
                    guard let kind = fileKindForbidden(file) else { return nil }
                    return manifestPackageRecord(
                        source,
                        severity: severity,
                        identifier: "file kind",
                        message: "[file kind]: a package's code is Swift: no script and no Makefile, and C, C++ or "
                            + "Objective-C only in a `… Shims` target. `\(file)` is \(kind); write it in Swift, or "
                            + "move it into a `… Shims` target."
                    )
                },
                coverage: .measured
            )
        }
    )
}

private let fileKindScripts: Swift::Set<Swift::String> = ["sh", "bash", "zsh", "py", "jq", "rb", "pl", "js", "mjs", "ts"]
private let fileKindC: Swift::Set<Swift::String> = ["c", "h", "cc", "cpp", "hpp", "m", "mm"]

private func fileKindForbidden(_ path: Swift::String) -> Swift::String? {
    let components = path.split(separator: "/").map(Swift::String.init)
    guard let name = components.last else { return nil }
    if components.contains(where: { $0.hasPrefix(".") }) { return nil }
    if name == "Makefile" || name == "GNUmakefile" { return "a Makefile" }
    guard let dot = name.lastIndex(of: "."), dot != name.startIndex else { return nil }
    let suffix = Swift::String(name[name.index(after: dot)...]).lowercased()
    if fileKindScripts.contains(suffix) { return "a script" }
    if fileKindC.contains(suffix), !components.dropLast().contains(where: { $0.hasSuffix("Shims") }),
        !components.contains("Tests")
    {
        return "C outside a `… Shims` target"
    }
    return nil
}

private func fileKindFiles(under root: Swift::String, relative: Swift::String) -> [Swift::String] {
    let folder = relative.isEmpty ? root : root + "/" + relative
    let directory: File.Directory
    do { directory = try File.Directory(validating: folder) } catch { return [] }
    var files: [Swift::String] = []
    for name in Lint.Scope.File.entries(in: directory) {
        let path = relative.isEmpty ? name : relative + "/" + name
        if Lint.Scope.File.isDirectory(root + "/" + path) {
            guard !Lint.Scope.File.skipped.contains(name), !name.hasPrefix(".") else { continue }
            files += fileKindFiles(under: root, relative: path)
        } else {
            files.append(path)
        }
    }
    return files
}
