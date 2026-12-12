public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `empty source file` = Lint.Rule(
        id: "empty source file",
        default: .error,
        controls: [
            .init(
                id: "empty source file nothing",
                source: "",
                path: "Sources/Structure Core/exports.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "empty source file blank lines",
                source: "\n\n  \n",
                path: "Tests/Structure Core Tests/Value Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "empty source file import",
                source: "public import Lint\n",
                path: "Sources/Structure Core/exports.swift",
                expectation: .clean
            ),
            .init(
                id: "empty source file empty extension",
                source: "extension Value {}\n",
                path: "Sources/Structure Core/Value.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard structureEmptySourceFileApplies(source.file.name.path), structureIsEmptySource(source.tree) else {
                return []
            }
            return [
                Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: Text.Line.Number(1),
                        column: Text.Line.Column(_unchecked: Cardinal.one)
                    ),
                    severity: severity,
                    identifier: "empty source file",
                    message: structureEmptySourceFileMessage
                )
            ]
        },
        repair: { source in
            guard structureEmptySourceFileApplies(source.file.name.path), structureIsEmptySource(source.tree),
                structureEmptySourceFileDeletable(source)
            else {
                return .unchanged
            }
            return .edits([.delete(path: source.path)])
        }
    )
}

@usableFromInline
internal let structureEmptySourceFileMessage: Swift::String =
    "[empty source file]: a Swift file holds code. A file with nothing but white space is deleted "
    + "(`rule codes lint --fix` does, unless it is the only source of its target or the manifest names it)."

// swift-linter:disable:next raw concept
// REASON: package-relative paths as the index keys them, compared by component; the manifest is read where the linter read the file.
internal func structureEmptySourceFileDeletable(_ source: borrowing Lint.Source.Parsed) -> Swift::Bool {
    let own = source.path.underlying
    let parts = own.split(separator: "/")
    guard parts.count > 2, let filename = parts.last else { return false }
    let target = parts.prefix(2)
    let siblings = source.index.imports.keys.contains { other in
        other != own && other.split(separator: "/").prefix(2).elementsEqual(target)
    }
    guard siblings else { return false }
    let absolute = source.file.name.path
    guard absolute.hasSuffix(own) else { return false }
    let root = Swift::String(absolute.dropLast(own.count))
    guard let manifest = structureFileText(at: root + "Package.swift") else { return false }
    return !(manifest.contains("sources:") && manifest.contains(Swift::String(filename)))
}

internal func structureEmptySourceFileApplies(_ path: Swift::String) -> Swift::Bool {
    path.hasSuffix(".swift")
        && (path.hasPrefix("Sources/") || path.contains("/Sources/")
            || path.hasPrefix("Tests/") || path.contains("/Tests/"))
}

internal func structureIsEmptySource(_ tree: SourceFileSyntax) -> Swift::Bool {
    tree.statements.isEmpty
        && tree.endOfFileToken.leadingTrivia.allSatisfy { piece in
            switch piece {
            case .spaces, .tabs, .newlines, .carriageReturns, .carriageReturnLineFeeds, .formfeeds, .verticalTabs:
                true

            default:
                false
            }
        }
}
