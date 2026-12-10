public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {

    public static let `owned api` = Lint.Rule(
        id: "owned api",
        default: .warning,
        controls: [
            .init(
                id: "owned api file manager",
                source: "let files = FileManager.default",
                path: "Sources/Almanac SQLite/Originals.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "owned api qualified",
                source: "try Foundation.FileManager.default.removeItem(at: url)",
                path: "Sources/Almanac SQLite/Originals.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "owned api security scope",
                source: "let scoped = url.startAccessingSecurityScopedResource()",
                path: "Sources/Almanac SQLite/Originals.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "owned api power",
                source: "let hot = ProcessInfo.processInfo.thermalState == .serious",
                path: "Sources/Almanac Reading/Processing.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "owned api reading a file",
                source: "let bytes = try Data(contentsOf: url)",
                path: "Sources/Dossier Reading/Reading.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "owned api pdf document",
                source: "let document = PDFDocument(url: url)",
                path: "Sources/Dossier Shelf/Placement.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "owned api type alias",
                source: "typealias Files = FileManager",
                path: "Sources/Almanac/Files.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "owned api in its owner",
                source: "let files = FileManager.default\nlet scoped = url.startAccessingSecurityScopedResource()",
                path: "Sources/File System Foundation Integration/File.Bookmark.swift",
                expectation: .clean
            ),
            .init(
                id: "owned api power in its owner",
                source: "let hot = ProcessInfo.processInfo.thermalState == .serious",
                path: "Sources/Lector Darwin/Lector.Queue.Power+Darwin.swift",
                expectation: .clean
            ),
            .init(
                id: "owned api pdf document in its owner",
                source: "let document = PDFDocument(data: data)",
                path: "Sources/Lector PDFKit/Lector.PDF+PDFKit.swift",
                expectation: .clean
            ),
            .init(
                id: "owned api in a comment or string",
                source: "// FileManager is not used here\nlet name = \"FileManager\"",
                path: "Sources/Almanac/Notes.swift",
                expectation: .clean
            ),
            .init(
                id: "owned api near miss",
                source: "let manager = File.Manager()\nlet bytes = try Data(count: 4)",
                path: "Sources/Almanac/Files.swift",
                expectation: .clean
            ),
            .init(
                id: "owned api foundation process",
                source: "let process = Process()\nprocess.executableURL = url\nprocess.standardOutput = Pipe()\nprocess.waitUntilExit()",
                path: "Sources/Orchard Stats/Stats.swift",
                expectation: .findings(4)
            ),
            .init(
                id: "owned api swift process",
                source: "let output = try Process.Spawn.run(Process.Spawn.Configuration(executable: path))",
                path: "Sources/Orchard Stats/Stats.swift",
                expectation: .clean
            ),
            .init(
                id: "owned api in tests",
                source: "let files = FileManager.default",
                path: "Tests/Almanac Tests/Originals Tests.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard !Lint.Scope.Target.isTest(source.path) else { return [] }
            let target = Lint.Scope.Target.name(of: source.path)
            var records: [Diagnostic.Record] = []
            Lint.Syntax.walk(in: source.tree) { node in
                let name: Swift::String?
                if let ref = node.as(DeclReferenceExprSyntax.self) {
                    let text = ref.baseName.text
                    name = (text != "contentsOf" && Lint.Framework.API.owners[text] != nil) ? text : nil
                } else if let ident = node.as(IdentifierTypeSyntax.self) {
                    let text = ident.name.text
                    name = (text != "contentsOf" && Lint.Framework.API.owners[text] != nil) ? text : nil
                } else if let call = node.as(FunctionCallExprSyntax.self) {
                    let labels = call.arguments.compactMap { $0.label?.text }
                    if labels.contains("resolvingBookmarkData") {
                        name = "resolvingBookmarkData"
                    } else if labels.isEmpty, call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == "Process" {
                        name = "Process()"
                    } else if labels.first == "contentsOf", ownedAPICallee(call) == "Data" {
                        name = "contentsOf"
                    } else {
                        name = nil
                    }
                } else {
                    name = nil
                }
                if let name, !Lint.Framework.API.owns(target, name) {
                    records.append(
                        source.record(
                            at: node,
                            severity: severity,
                            identifier: "owned api",
                            message: `owned api message`(name)
                        )
                    )
                }
                return .visitChildren
            }
            return records
        }
    )
}

package func `owned api message`(_ name: Swift::String) -> Swift::String {
    let owner = Lint.Framework.API.owners[name] ?? ""
    let replacement = Lint.Framework.API.replacements[name] ?? "swift-file-system"
    let place = owner.isEmpty ? "No target may use it; use \(replacement)." : "Only a target named '…\(owner)' may."
    return "[owned api]: `\(name)` is reached outside its owner. \(place) Fix: call the owner's API "
        + "(swift-file-system, the core's interfaces) instead. Uses through a typealias are not tracked."
}

private func ownedAPICallee(_ node: FunctionCallExprSyntax) -> Swift::String? {
    if let reference = node.calledExpression.as(DeclReferenceExprSyntax.self) { return reference.baseName.text }
    if let member = node.calledExpression.as(MemberAccessExprSyntax.self), member.declName.baseName.text == "init",
        let base = member.base?.as(DeclReferenceExprSyntax.self)
    {
        return base.baseName.text
    }
    return nil
}
