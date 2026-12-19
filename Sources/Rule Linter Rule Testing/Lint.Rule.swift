public import Lint
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `unchecked test` = Lint.Rule(
        id: "unchecked test",
        default: .warning,
        controls: [
            .init(
                id: "unchecked test under an Apple device platform",
                source: "#if os(iOS)\n@Test func `fixture`() {}\n#endif",
                path: "Tests/Fixture Tests/Fixture Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "unchecked test under a checked platform",
                source: "#if os(macOS)\n@Test func `fixture`() {}\n#endif",
                path: "Tests/Fixture Tests/Fixture Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "unchecked test disabled without an issue",
                source: "@Test(.disabled(\"flaky\")) func `fixture`() {}",
                path: "Tests/Fixture Tests/Fixture Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "unchecked test disabled with its issue",
                source: "@Test(.disabled(\"flaky\"), .bug(\"https://github.com/rule-codes/rule/issues/1\")) func `fixture`() {}",
                path: "Tests/Fixture Tests/Fixture Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "unchecked test outside tests",
                source: "#if os(iOS)\n@Test func `fixture`() {}\n#endif",
                path: "Sources/Fixture/Fixture.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            if Manifest.isUpstream(source.index.license) { return [] }
            let filePath = source.file.name.path
            let components = source.path.underlying.split(separator: "/", omittingEmptySubsequences: true)
            guard components.contains("Tests"), !components.contains("Fixtures"),
                !components.contains(where: { $0.hasPrefix(".") })
            else { return [] }
            let graph = ManifestPackageSources.of(source)?.graph
            let visitor = TestingUncheckedTestVisitor(
                declared: Swift::Set(graph?.traits ?? []),
                defaults: graph?.defaultTraits ?? []
            )
            visitor.walk(source.tree)
            return visitor.found.map { position, message in
                let location = source.converter.location(for: position)
                return Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: filePath,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "unchecked test",
                    message: message
                )
            }
        }
    )
}

extension Lint.Rule {
    public static let `untimed test` = Lint.Rule(
        id: "untimed test",
        default: .warning,
        controls: [
            .init(
                id: "untimed test socket without a limit",
                source: "@Test func `echoes`() async throws {\n    let listener = try await Socket.TCP.Listener.bind(port: 0)\n}",
                path: "Tests/Fixture Tests/Fixture Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "untimed test socket with its own limit",
                source:
                    "@Test(.timeLimit(.minutes(1))) func `echoes`() async throws {\n"
                    + "    let listener = try await Socket.TCP.Listener.bind(port: 0)\n}",
                path: "Tests/Fixture Tests/Fixture Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "untimed test socket with a limit on its suite",
                source:
                    "@Suite(.timeLimit(.minutes(1))) struct Echo {\n    @Test func `echoes`() async throws {\n"
                    + "        let listener = try await Socket.TCP.Listener.bind(port: 0)\n    }\n}",
                path: "Tests/Fixture Tests/Fixture Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "untimed test async without a limit",
                source: "@Test func `writes`() async throws {\n    try await Task { try await database.insert(row) }.value\n}",
                path: "Tests/Fixture Tests/Fixture Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "untimed test async with a limit on its suite",
                source:
                    "@Suite(.timeLimit(.minutes(1))) struct Store {\n    @Test func `writes`() async throws {\n"
                    + "        try await Task { try await database.insert(row) }.value\n    }\n}",
                path: "Tests/Fixture Tests/Fixture Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "untimed test pure value",
                source: "@Test func `adds`() {\n    #expect(1 + 1 == 2)\n}",
                path: "Tests/Fixture Tests/Fixture Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "untimed test outside tests",
                source: "@Test func `echoes`() async throws {\n    let listener = try await Socket.TCP.Listener.bind(port: 0)\n}",
                path: "Sources/Fixture/Fixture.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            if Manifest.isUpstream(source.index.license) { return [] }
            let filePath = source.file.name.path
            let components = source.path.underlying.split(separator: "/", omittingEmptySubsequences: true)
            guard components.contains("Tests"), !components.contains("Fixtures"),
                !components.contains(where: { $0.hasPrefix(".") })
            else { return [] }
            let visitor = TestingUntimedTestVisitor()
            visitor.walk(source.tree)
            return visitor.untimed().map { position, message in
                let location = source.converter.location(for: position)
                return Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: filePath,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "untimed test",
                    message: message
                )
            }
        }
    )
}
