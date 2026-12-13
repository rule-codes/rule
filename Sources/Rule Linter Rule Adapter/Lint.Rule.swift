public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {

    public static let `framework import` = Lint.Rule(
        id: "framework import",
        default: .warning,
        controls: [
            .init(
                id: "framework import in a core target",
                source: "import PDFKit",
                path: "Sources/Lector/Lector+Extract.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "framework import re-exported",
                source: "@_exported public import Vision",
                path: "Sources/Lector Text/exports.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "framework import of one declaration",
                source: "import struct PDFKit.PDFDocument",
                path: "Sources/Dossier Shelf/Placement.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "framework import inside a conditional",
                source: """
                    #if os(macOS)
                    import PDFKit
                    #endif
                    """,
                path: "Sources/Lector/Lector+Extract.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "framework import in its adapter",
                source: "import PDFKit\nimport CoreGraphics",
                path: "Sources/Lector PDFKit/Lector.PDF+PDFKit.swift",
                expectation: .clean
            ),
            .init(
                id: "framework import in its adapter's tests",
                source: "import PDFKit",
                path: "Tests/Lector PDFKit Tests/Lector.PDF Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "framework import as a view's companion",
                source: "import SwiftUI\nimport PDFKit",
                path: "Sources/Almanac SwiftUI/Retrieval.View.Preview.swift",
                expectation: .clean
            ),
            .init(
                id: "framework import as a drawing's companion",
                source: "import CoreGraphics\nimport CoreText\nimport ImageIO\nimport UniformTypeIdentifiers",
                path: "Sources/Acme Books CoreGraphics/Acme_Books.Brand.swift",
                expectation: .clean
            ),
            .init(
                id: "framework import as a movie's companion",
                source: "import AVFoundation\nimport CoreGraphics",
                path: "Sources/Acme Books Film AVFoundation/Acme_Books_Film.Movie.swift",
                expectation: .clean
            ),
            .init(
                id: "framework import beyond a drawing's companions",
                source: "import AVFoundation",
                path: "Sources/Acme Books CoreGraphics/Acme_Books.Brand.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "framework import near miss",
                source: "import PDFKit",
                path: "Sources/Lector PDFKitty/Lector.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "framework import bare filename",
                source: "import PDFKit",
                path: "main.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "framework import of swift-feature modules",
                source: "import Feature\nimport Feature_Interface\nimport Dependencies",
                path: "Sources/Lookout Feature/Settings.swift",
                expectation: .clean
            ),
            .init(
                id: "framework import portable module",
                source: "import Foundation\nimport Dispatch\nimport Observation",
                path: "Sources/Lector/Lector.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            Lint.Syntax.collect(ImportDeclSyntax.self, in: source.tree).compactMap { node -> Diagnostic.Record? in
                guard let module = node.path.first?.name.text,
                    !Lint.Framework.admits(module, at: source.path)
                else { return nil }
                return source.record(
                    at: node,
                    severity: severity,
                    identifier: "framework import",
                    message: `framework import message`(module)
                )
            }
        }
    )
}

package func `framework import message`(_ module: Swift::String) -> Swift::String {
    "[framework import] [L7]: `\(module)` is Apple-only and is imported outside its adapter. Only a target "
        + "named '… \(module)' may import it (or its test target). Fix: move the code into that adapter, "
        + "behind the core interface it implements. This checks the import, not that the adapter implements an "
        + "interface."
}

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
                    name =
                        if labels.contains("resolvingBookmarkData") {
                            "resolvingBookmarkData"
                        } else if labels.isEmpty, call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == "Process" {
                            "Process()"
                        } else if labels.first == "contentsOf", ownedAPICallee(call) == "Data" {
                            "contentsOf"
                        } else {
                            nil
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
