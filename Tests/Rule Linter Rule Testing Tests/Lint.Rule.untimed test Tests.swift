#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `untimed test Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`untimed test Tests` {
        static func findings(_ source: Swift::String) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: "Tests/Fixture Tests/Fixture Tests.swift")
            return Lint.Rule.`untimed test`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`untimed test Tests`.Unit {
        @Test
        func `a socket test without a time limit is a finding`() {
            let findings = `Lint.Rule Tests`.`untimed test Tests`.findings(
                "@Test func `echoes`() async throws {\n    let listener = try await Socket.TCP.Listener.bind(port: 0)\n}"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.identifier == "untimed test")
            #expect(findings.first?.message.contains("`Socket.TCP.Listener.bind`") == true)
        }

        @Test
        func `a socket test with its own time limit is no finding`() {
            let source =
                "@Test(.timeLimit(.minutes(1))) func `echoes`() async throws {\n"
                + "    let listener = try await Socket.TCP.Listener.bind(port: 0)\n}"
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings(source).isEmpty)
        }

        @Test
        func `a socket test whose suite has a time limit is no finding`() {
            let source =
                "@Suite(.timeLimit(.minutes(1))) struct Echo {\n    @Test func `echoes`() async throws {\n"
                + "        let listener = try await Socket.TCP.Listener.bind(port: 0)\n    }\n}"
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings(source).isEmpty)
        }

        @Test
        func `a pure value test is no finding`() {
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings("@Test func `adds`() {\n    #expect(1 + 1 == 2)\n}").isEmpty)
        }

        @Test
        func `a test that awaits a continuation is a finding`() {
            let source = "@Test func `resumes`() async {\n    await withCheckedContinuation { $0.resume() }\n}"
            let findings = `Lint.Rule Tests`.`untimed test Tests`.findings(source)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("`withCheckedContinuation`") == true)
        }

        @Test
        func `an async test that only awaits another task is a finding`() {
            let source = "@Test func `writes`() async throws {\n    try await Task { try await database.insert(row) }.value\n}"
            let findings = `Lint.Rule Tests`.`untimed test Tests`.findings(source)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("is `async`") == true)
        }

        @Test
        func `an async test whose suite has a time limit is no finding`() {
            let source =
                "@Suite(.timeLimit(.minutes(1))) struct Store {\n    @Test func `writes`() async throws {\n"
                + "        try await Task { try await database.insert(row) }.value\n    }\n}"
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings(source).isEmpty)
        }

        @Test
        func `a test that waits on a semaphore is a finding`() {
            let source = "@Test func `signals`() {\n    let semaphore = DispatchSemaphore(value: 0)\n    semaphore.wait()\n}"
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings(source).count == 1)
        }

        @Test
        func `a test that spawns a process is a finding`() {
            let source = "@Test func `runs`() throws {\n    _ = try Process.Spawn.run(configuration)\n}"
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings(source).count == 1)
        }
    }

    extension `Lint.Rule Tests`.`untimed test Tests`.`Edge Case` {
        @Test
        func `a checkout under a hidden folder is judged by its path in the package`() {
            let parsed = Lint.Source.parsed(
                from: "@Test func `echoes`() async throws {\n    let listener = try await Socket.TCP.Listener.bind(port: 0)\n}",
                file: "/__w/.github/.github/work/lintfleet/fixture/Tests/Fixture Tests/Fixture Tests.swift",
                path: Path::Path(stringLiteral: "Tests/Fixture Tests/Fixture Tests.swift")
            )
            #expect(Lint.Rule.`untimed test`.observe(parsed, .warning).findings.count == 1)
        }

        @Test
        func `a limit on a suite declared in the same file reaches the tests of its extension`() {
            let source =
                "extension Socket.Test {\n    @Suite(.timeLimit(.minutes(1))) struct Echo {}\n}\n"
                + "extension Socket.Test.Echo {\n    @Test func `echoes`() async throws {\n"
                + "        _ = try await Socket.TCP.Listener.bind(port: 0)\n    }\n}"
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings(source).isEmpty)
        }

        @Test
        func `I O in a helper of the same file is a finding`() {
            let source =
                "@Test func `echoes`() async throws {\n    try await serve()\n}\n"
                + "private func serve() async throws {\n    let connection = try await listener.accept()\n}"
            let findings = `Lint.Rule Tests`.`untimed test Tests`.findings(source)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("`.accept(…)`") == true)
        }

        @Test
        func `a value of an I O namespace is no finding`() {
            let source = "@Test func `parses`() {\n    #expect(Socket.IP.Address(\"::1\") != nil)\n}"
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings(source).isEmpty)
        }

        @Test
        func `an initializer of an I O type is no finding`() {
            let source = "@Test func `holds its path`() {\n    let directory = File.Directory(path)\n    #expect(directory.path == path)\n}"
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings(source).isEmpty)
        }

        @Test
        func `a test outside the tests is not judged`() {
            let parsed = Lint.Source.parsed(
                from: "@Test func `echoes`() async throws {\n    _ = try await Socket.TCP.Listener.bind(port: 0)\n}",
                file: "Sources/Fixture/Fixture.swift"
            )
            #expect(Lint.Rule.`untimed test`.observe(parsed, .warning).findings.isEmpty)
        }
    }
#endif
