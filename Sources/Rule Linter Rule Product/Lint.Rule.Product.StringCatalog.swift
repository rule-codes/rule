internal import File_System
public import Lint
internal import Linter_Rule_Scope
internal import Rule_Linter_Rule_Manifest
internal import Rule_Linter_Rule_Seam

extension Lint.Rule {
    public static let `string catalog` = Lint.Rule(
        id: "string catalog",
        default: .warning,
        controls: [
            .init(
                id: "string catalog of the interface",
                source: "let package = Package(name: \"census-app\")",
                path: "Package.swift",
                expectation: .findings(1),
                documents: ["Sources/Census App/Localizable.xcstrings", "Sources/Census App/InfoPlist.xcstrings"]
            ),
            .init(
                id: "string catalog what the system reads",
                source: "let package = Package(name: \"census-app\")",
                path: "Package.swift",
                expectation: .clean,
                documents: ["Sources/Census App/InfoPlist.xcstrings", "Sources/Census App/AppShortcuts.xcstrings"]
            ),
        ],
        observe: { source, severity in
            guard let folder = Lint.Seam.Manifest.prefix(of: source.path.underlying) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let catalogs: [(path: Swift::String, keys: [Swift::String]?)]
            var admitted: Swift::Set<Swift::String> = []
            if let root = Lint.Scope.File.root(of: source) {
                let files = stringCatalogFiles(under: root, relative: folder + "Sources")
                catalogs = files.filter { $0.hasSuffix(".xcstrings") }.map { path in
                    (path, Lint.Scope.File.text(at: root + "/" + path).map(stringCatalogKeys) ?? [])
                }
                for path in files where path.hasSuffix(".swift") {
                    guard let text = Lint.Scope.File.text(at: root + "/" + path), text.contains("import AppIntents") else {
                        continue
                    }
                    admitted.formUnion(stringCatalogLiterals(text))
                }
            } else {
                catalogs = source.index.documents.filter { $0.hasPrefix(folder) && $0.hasSuffix(".xcstrings") }.sorted()
                    .map { ($0, nil) }
            }
            let statement =
                "[string catalog] [V2]: a product's words live in its `Words` target; a String Catalog holds only "
                + "what the system reads from one: `Info.plist` strings, App Shortcuts phrases and App Intents titles."
            var findings: [Diagnostic.Record] = []
            for catalog in catalogs {
                let name = catalog.path.split(separator: "/").last.map(Swift::String.init) ?? catalog.path
                guard name != "InfoPlist.xcstrings", name != "AppShortcuts.xcstrings" else { continue }
                guard let keys = catalog.keys else {
                    findings.append(
                        manifestPackageRecord(
                            source,
                            severity: severity,
                            identifier: "string catalog",
                            message: statement + " `\(catalog.path)` is a catalog of the interface; move its words "
                                + "into the `Words` target."
                        )
                    )
                    continue
                }
                for key in keys where !admitted.contains(key) {
                    findings.append(
                        manifestPackageRecord(
                            source,
                            severity: severity,
                            identifier: "string catalog",
                            message: statement + " `\(key)` in `\(catalog.path)` is no App Intents title; move it "
                                + "into the `Words` target."
                        )
                    )
                }
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

private func stringCatalogFiles(under root: Swift::String, relative: Swift::String) -> [Swift::String] {
    let directory: File.Directory
    do { directory = try File.Directory(validating: root + "/" + relative) } catch { return [] }
    var files: [Swift::String] = []
    for name in Lint.Scope.File.entries(in: directory) {
        let path = relative + "/" + name
        if Lint.Scope.File.isDirectory(root + "/" + path) {
            guard !Lint.Scope.File.skipped.contains(name) else { continue }
            files += stringCatalogFiles(under: root, relative: path)
        } else {
            files.append(path)
        }
    }
    return files
}

private func stringCatalogKeys(_ text: Swift::String) -> [Swift::String] {
    let characters = Swift::Array(text)
    guard let start = text.firstRange(of: "\"strings\"") else { return [] }
    var index = text.distance(from: text.startIndex, to: start.upperBound)
    while index < characters.count, characters[index] != "{" { index += 1 }
    var depth = 0
    var keys: [Swift::String] = []
    var expectingKey = true
    while index < characters.count {
        let character = characters[index]
        if character == "\"" {
            var end = index + 1
            var value = ""
            while end < characters.count, characters[end] != "\"" {
                if characters[end] == "\\", end + 1 < characters.count { end += 1 }
                value.append(characters[end])
                end += 1
            }
            if depth == 1, expectingKey { keys.append(value) }
            index = end
        } else if character == "{" || character == "[" {
            depth += 1
            expectingKey = true
        } else if character == "}" || character == "]" {
            depth -= 1
            if depth == 0 { break }
        } else if character == ":" {
            expectingKey = false
        } else if character == "," {
            expectingKey = true
        }
        index += 1
    }
    return keys
}

private func stringCatalogLiterals(_ text: Swift::String) -> Swift::Set<Swift::String> {
    var literals: Swift::Set<Swift::String> = []
    var current: Swift::String?
    for character in text {
        if character == "\"" {
            if let value = current {
                literals.insert(value)
                current = nil
            } else {
                current = ""
            }
        } else if character == "\n" {
            current = nil
        } else {
            current?.append(character)
        }
    }
    return literals
}
