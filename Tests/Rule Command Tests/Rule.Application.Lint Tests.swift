import Command
import File_System
import Git
import Rule
import Rule_Repository_Policy
import Rule_Source
import Testing

import struct Swift.String

@testable import Rule_Command

@Test
func `lint takes no argument, and --fix and --report when given`() throws {
    let plain = try Command.parse(Rule.Application.Lint.self, from: [], initial: .init())
    #expect(!plain.fix)
    #expect(plain.report.isEmpty)

    let fixing = try Command.parse(
        Rule.Application.Lint.self,
        from: ["--fix", "--report", "/tmp/report.json"],
        initial: .init()
    )
    #expect(fixing.fix)
    #expect(fixing.report == "/tmp/report.json")

    #expect(throws: Command.Error.self) {
        _ = try Command.parse(
            Rule.Application.Lint.self,
            from: ["--repository", "swift-atoms/swift-geometry"],
            initial: .init()
        )
    }
}

@Test
func `rule codes lint is a verb of the rule command`() throws {
    let command = try Command.parse(
        Rule.Application.CLI.self,
        from: ["lint", "--fix"],
        initial: .lint(.init())
    )
    guard case .lint(let lint) = command else {
        Issue.record("rule codes lint parsed as another verb")
        return
    }
    #expect(lint.fix)
}

@Test
func `lint takes --rules, and --kind with it`() throws {
    let listing = try Command.parse(
        Rule.Application.Lint.self,
        from: ["--rules", "--kind", "test"],
        initial: .init()
    )
    #expect(listing.rules)
    #expect(listing.kind == "test")
    #expect(try Rule.Application.Lint.selection(rules: true, kind: "test", fix: false, report: "") == .test)
    #expect(try Rule.Application.Lint.selection(rules: true, kind: "", fix: false, report: "") == nil)
    #expect(try Rule.Application.Lint.selection(rules: false, kind: "", fix: true, report: "r.json") == nil)
}

@Test(arguments: [
    (true, "header", false, ""),
    (false, "test", false, ""),
    (true, "", true, ""),
    (true, "source", false, "report.json"),
])
func `lint refuses a kind that is none, --kind alone, and --rules with --fix or --report`(
    rules: Bool,
    kind: String,
    fix: Bool,
    report: String
) {
    #expect(throws: Rule.Error.self) {
        _ = try Rule.Application.Lint.selection(rules: rules, kind: kind, fix: fix, report: report)
    }
}

@Test
func `lint --fix names each file it wrote, made, moved or removed, then each file it left`() {
    let lines = Rule.Application.Lint.lines(
        Rule.Source.Repaired(
            rewritten: ["Sources/A.swift"],
            added: ["Sources/B.swift"],
            deleted: ["Sources/C.swift"],
            moved: [.init(from: "Sources/D.swift", to: "Sources/E.swift")],
            declined: [.init(file: "Sources/F.swift", reason: "no repair")]
        )
    )
    #expect(
        lines == [
            "fixed: Sources/A.swift",
            "fixed: Sources/B.swift (new file)",
            "fixed: Sources/D.swift -> Sources/E.swift",
            "fixed: Sources/C.swift (removed, its text is in another file)",
            "not fixed: Sources/F.swift: no repair",
        ]
    )
}

@Test
func `a package nested in a repository lints under the class the repository states at its top`() throws {
    let root = "/tmp/rule-lint-leaf-\(Swift.UInt.random(in: 0...Swift.UInt.max))"
    defer { Rule.Application.Sweep.remove(root) }
    try Rule.Application.Allocations.create("\(root)/.github")
    try Rule.Application.Allocations.create("\(root)/acme-books-app")
    try Rule.Application.Rename.write("class: product\n", to: Rule.Application.Compose.path("\(root)/.github/metadata.yaml"))
    let git = Git.Client()
    try git.initialize(at: try File.Path(root), worktree: .created)
    let leaf = try File.System.Canonical.resolve(File.Path("\(root)/acme-books-app"))
    #expect(try Rule.Application.Lint.deviation(at: leaf, using: git).kind == "product")
}
