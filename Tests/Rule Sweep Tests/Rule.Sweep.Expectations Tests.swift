import Foundation
import Git
import Path
import Rule
import Testing
import Time

@testable import Rule_Sweep

@Suite(.timeLimit(.minutes(1))) struct `Rule.Sweep.Expectations Tests` {
    @Test func `a removed expectation is found, named when its commit's message names its test`() throws {
        let root = NSTemporaryDirectory() + "rule-sweep-expectations/" + UUID().uuidString
        try FileManager.default.createDirectory(atPath: root + "/Tests/Parser Tests", withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(atPath: root) }
        let directory = try Path::Path(validating: root)
        let file = "Tests/Parser Tests/Parser Tests.swift"
        func write(_ text: String) throws { try Data(text.utf8).write(to: URL(fileURLWithPath: root + "/" + file)) }

        let client = Git.Client()
        try client.initialize(at: directory, worktree: .created)
        try client.configure("user.email", "sweep@rule.codes", at: directory)
        try client.configure("user.name", "Sweep Tests", at: directory)
        try write(
            """
            import Testing

            @Suite struct `Parser Tests` {
                @Test func `a number parses`() {
                    #expect(parse("12") == 12)
                    #expect(parse("-1") == -1)
                }

                @Test func `a string parses`() {
                    #expect(parse("a") == "a")
                    #expect(parse("") == "")
                }
            }

            """
        )
        try client.add(at: directory)
        let start = try client.commit(message: "Add the parser's tests", at: directory)
        try write(
            """
            import Testing

            @Suite struct `Parser Tests` {
                @Test func `a number parses`() {
                    #expect(parse("12") == 12)
                }

                @Test func `a string parses`() {
                    #expect(parse("a") == "a")
                    #expect(parse("") == "")
                }
            }

            """
        )
        try client.add(at: directory)
        let unnamed = try client.commit(message: "Tidy the parser", at: directory)
        try write(
            """
            import Testing

            @Suite struct `Parser Tests` {
                @Test func `a number parses`() {
                    #expect(parse("12") == 12)
                }

                @Test func `a string parses`() {
                    #expect(parse("a") == "a")
                }
            }

            """
        )
        try client.add(at: directory)
        let named = try client.commit(message: "Drop the empty input from `a string parses`: the parser refuses it now", at: directory)

        let findings = try Rule.Sweep.Expectations.findings(in: directory, after: start, through: named)
        #expect(
            findings == [
                .init(commit: unnamed.description, file: file, line: 6, kind: .expectation, test: "a number parses", named: false),
                .init(commit: named.description, file: file, line: 10, kind: .expectation, test: "a string parses", named: true),
            ]
        )
    }

    @Test func `a moved or edited expectation is no finding, a wider tolerance and a new disabled trait are`() {
        let patch = """
            diff --git a/Tests/A Tests/A.swift b/Tests/A Tests/A.swift
            index 1..2 100644
            --- a/Tests/A Tests/A.swift
            +++ b/Tests/A Tests/A.swift
            @@ -3 +3 @@
            -    @Test func `one`() {
            +    @Test(.disabled("flaky")) func `one`() {
            @@ -5,2 +5,2 @@
            -        #expect(a == 1)
            -        #expect(b.isApproximatelyEqual(to: 1, absoluteTolerance: 0.01))
            +        #expect(a == 2)
            +        #expect(b.isApproximatelyEqual(to: 1, absoluteTolerance: 0.1))
            @@ -9 +8,0 @@
            -        #expect(c == 3)
            @@ -20,0 +20 @@
            +        #expect(c == 3)
            diff --git a/Tests/A Tests/__Snapshots__/A/one.1.txt b/Tests/A Tests/__Snapshots__/A/one.1.txt
            index 1..2 100644
            --- a/Tests/A Tests/__Snapshots__/A/one.1.txt
            +++ b/Tests/A Tests/__Snapshots__/A/one.1.txt
            @@ -1 +1 @@
            -old
            +new
            """
        let commit = Git.Commit(
            id: Git.Object.ID(rawValue: String(repeating: "a", count: 40))!,
            message: "Loosen one",
            author: Git.Commit.Author(name: "A Tester", address: "tester@example.com"),
            time: Time.Instant(secondsSinceUnixEpoch: 0)
        )
        let findings = Rule.Sweep.Expectations.findings(of: commit, patch: patch, before: { _ in nil }, after: { _ in nil })
        #expect(findings.map(\.kind) == [.disabled, .tolerance, .reference])
        #expect(findings.map(\.line) == [3, 6, 1])
        #expect(findings.map(\.named) == [false, false, true])
    }
}
