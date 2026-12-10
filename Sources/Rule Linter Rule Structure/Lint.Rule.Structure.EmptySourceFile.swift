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
            guard structureEmptySourceFileApplies(source.file.name.path), structureIsEmptySource(source.tree) else {
                return .unchanged
            }
            return .edits([.delete(path: source.path)])
        }
    )
}

@usableFromInline
internal let structureEmptySourceFileMessage: Swift::String =
    "[empty source file]: a Swift file holds code. A file with nothing but white space is deleted "
    + "(`rule codes lint --fix` does)."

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
