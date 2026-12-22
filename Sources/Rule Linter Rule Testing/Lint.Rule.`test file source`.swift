public import Lint
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `test file source` = Lint.Rule(
        id: "test file source",
        default: .note,
        controls: [
            .init(
                id: "test file source in the same folder",
                source: "@Suite struct `Stack Tests` {}",
                path: "Tests/Fixture Tests/Collections/Stack Tests.swift",
                expectation: .clean,
                files: ["Sources/Fixture/Collections/Stack.swift": "public struct Stack {}"]
            ),
            .init(
                id: "test file source in another folder",
                source: "@Suite struct `Stack Tests` {}",
                path: "Tests/Fixture Tests/Stack Tests.swift",
                expectation: .findings(1),
                files: ["Sources/Fixture/Collections/Stack.swift": "public struct Stack {}"]
            ),
            .init(
                id: "test file source named for a topic",
                source: "@Suite struct `Security Tests` {}",
                path: "Tests/Fixture Tests/Security Tests.swift",
                expectation: .findings(1),
                files: ["Sources/Fixture/Stack.swift": "public struct Stack {}"]
            ),
            .init(
                id: "test file source with a raw identifier",
                source: "@Suite struct `Stack.pop first Tests` {}",
                path: "Tests/Fixture Tests/Stack.pop first Tests.swift",
                expectation: .clean,
                files: ["Sources/Fixture/Stack.`pop first`.swift": "extension Stack {}"]
            ),
            .init(
                id: "test file source helpers only",
                source: "struct Log {}",
                path: "Tests/Fixture Tests/Log.swift",
                expectation: .clean,
                files: ["Sources/Fixture/Stack.swift": "public struct Stack {}"]
            ),
            .init(
                id: "test file source of a journey",
                source: "@Suite struct `Shop.MCP Tests` {}",
                path: "Tests/Shop Journeys/Shop.MCP Tests.swift",
                expectation: .clean,
                files: ["Sources/Shop MCP/Shop.MCP.swift": "extension Shop { public enum MCP {} }"]
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard let test = Manifest.Test(source), let sources = test.sources else { return [] }
            let outline = `Testing Outline`(of: source.tree)
            guard !outline.isEmpty, let position = testingFileSuffixFirstDeclaration(in: source.tree) else { return [] }
            let named = sources.filter { $0.stem == test.subject }
            let message: Swift::String
            if named.isEmpty {
                message =
                    "[test file source]: no source file is named `\(test.subject ?? test.stem).swift`. A test file is "
                    + "named for the source file it tests: `F Tests.swift` for `F.swift`, in the same folder. Move "
                    + "each test to the file of the outermost declaration it calls."
            } else if test.front || named.contains(where: { $0.folders == test.folders }) {
                return []
            } else {
                let folder = named[0].folders.joined(separator: "/")
                message =
                    "[test file source]: `\(named[0].stem).swift` is in "
                    + (folder.isEmpty ? "the target's own folder" : "the folder `\(folder)`")
                    + ", so its test file belongs in the same folder of `\(test.base)`."
            }
            return [source.record(at: position, severity: severity, identifier: "test file source", message: message)]
        }
    )
}
