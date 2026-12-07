public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `canonical settings tail` = Lint.Rule(
        id: "canonical settings tail",
        default: .warning,
        controls: [
            .init(
                id: "canonical settings tail canonical",
                source: "let package = Package(name: \"Fixture\")\n\n" + manifestCanonicalSettingsTail,
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "canonical settings tail missing",
                source: "let package = Package(name: \"Fixture\")\n",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "canonical settings tail drifted",
                source: "let package = Package(name: \"Fixture\")\n\n"
                    + "for target in package.targets {\n"
                    + "    target.swiftSettings = [.strictMemorySafety()]\n"
                    + "}\n",
                path: "Package.swift",
                expectation: .findings(1)
            ),
        ],
        observe: { source, severity in
            guard manifestIsPackageManifest(source.file.name.path, path: source.path.underlying, text: source.tree.description) else {
                return Lint.Rule.Observation(
                    findings: [],
                    coverage: .measured,
                    applicability: .inapplicable
                )
            }
            let text = source.tree.description
            let tail = text.range(of: manifestCanonicalSettingsTailHead).map { Swift::String(text[$0.lowerBound...]) }
            guard manifestCanonicalSettingsTailNormalized(tail) != manifestCanonicalSettingsTailNormalized(manifestCanonicalSettingsTail)
            else {
                return Lint.Rule.Observation(findings: [], coverage: .measured)
            }
            let line =
                text.range(of: manifestCanonicalSettingsTailHead)
                .map { text[..<$0.lowerBound].count(where: { $0 == "\n" }) + 1 } ?? 1
            let reason =
                tail == nil
                ? "the manifest must end with the canonical settings tail"
                : "the settings tail differs from the canonical shape"
            return Lint.Rule.Observation(
                findings: [
                    Diagnostic.Record(
                        location: Source.Location(
                            fileID: source.file.name.id,
                            filePath: source.file.name.path,
                            line: Text.Line.Number(UInt(line)),
                            column: Text.Line.Column(_unchecked: Cardinal(UInt(1)))
                        ),
                        severity: severity,
                        identifier: "canonical settings tail",
                        message: "[canonical settings tail] [PACKAGE-SETTINGS-TAIL]: \(reason); "
                            + "this rule's repair rewrites it to the canonical shape."
                    )
                ],
                coverage: .measured
            )
        },
        repair: { source in
            guard manifestIsPackageManifest(source.file.name.path, path: source.path.underlying, text: source.tree.description) else { return .unchanged }
            let text = source.tree.description
            let tail = text.range(of: manifestCanonicalSettingsTailHead).map { Swift::String(text[$0.lowerBound...]) }
            return
                if manifestCanonicalSettingsTailNormalized(tail)
                == manifestCanonicalSettingsTailNormalized(manifestCanonicalSettingsTail)
            {
                .unchanged
            } else if let tail, let dropped = manifestCanonicalSettingsTailDropped(tail) {
                .refused(.ambiguousRepair("the tail holds \(dropped), which the canonical tail drops; it can change what the package's code is"))
            } else if let contents = manifestCanonicalSettingsTailRewrite(text) {
                .edits([.rewrite(path: source.path, contents: contents)])
            } else {
                .refused(.ambiguousRepair("code follows the settings loop, or the loop is unbalanced"))
            }
        }
    )
}

@usableFromInline
internal let manifestCanonicalSettingsTailHead: Swift::String = "for target in package.targets"

@usableFromInline
internal let manifestCanonicalSettingsTail: Swift::String = """
    for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
        target.swiftSettings = (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
    }

    """

internal func manifestCanonicalSettingsTailNormalized(_ text: Swift::String?) -> Swift::String? {
    text.map { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
}

internal func manifestCanonicalSettingsTailRewrite(_ text: Swift::String) -> Swift::String? {
    guard let head = text.range(of: manifestCanonicalSettingsTailHead) else {
        return Swift::String(text.reversed().drop(while: \.isWhitespace).reversed())
            + "\n\n" + manifestCanonicalSettingsTail
    }
    var depth = 0
    for index in text[head.lowerBound...].indices {
        switch text[index] {
        case "{":
            depth += 1

        case "}":
            depth -= 1
            if depth == 0 {
                return text[text.index(after: index)...].allSatisfy(\.isWhitespace)
                    ? Swift::String(text[..<head.lowerBound]) + manifestCanonicalSettingsTail
                    : nil
            }

        default:
            break
        }
    }
    return nil
}

/// The first setting of `tail` that the canonical tail drops and that the package's code may need: anything but an
/// upcoming feature, strict memory safety or the treatment of warnings. A `.define` that a source reads under `#if`
/// decides which declarations exist, so taking it away can remove a conformance that only another package uses
/// (rule-codes/tagged lost `AtomicRepresentable` so). An experimental feature admits syntax the code may use, so
/// taking it away breaks the build (rule-codes/memory lost `RawLayout` so); which targets need it is not the
/// repair's to decide.
internal func manifestCanonicalSettingsTailDropped(_ tail: Swift::String) -> Swift::String? {
    let canonical = manifestCanonicalSettingsTailNormalized(manifestCanonicalSettingsTail) ?? ""
    let harmless = [".enableUpcomingFeature(", ".strictMemorySafety(", ".treatAllWarnings("]
    var rest = Swift::Substring(tail)
    while let start = rest.range(of: "\n") {
        rest = rest[start.upperBound...]
        let line = rest.prefix { $0 != "\n" }.trimmingPrefix(while: \.isWhitespace)
        guard line.hasPrefix("."), !harmless.contains(where: { line.hasPrefix($0) }) else { continue }
        let setting = Swift::String(line.reversed().drop { $0 == "," || $0.isWhitespace }.reversed())
        guard !canonical.contains(manifestCanonicalSettingsTailNormalized(setting) ?? setting) else { continue }
        return "`\(setting)`"
    }
    return nil
}
