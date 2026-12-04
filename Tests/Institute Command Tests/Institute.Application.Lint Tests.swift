import Command
import File_System
import Institute_Model
import Institute_Source
import Testing

import struct Swift.String

@testable import Institute_Command

@Test
func `lint takes no argument, and --fix and --report when given`() throws {
    let plain = try Command.parse(Institute.Application.Lint.self, from: [], initial: .init())
    #expect(!plain.fix)
    #expect(plain.report.isEmpty)

    let fixing = try Command.parse(
        Institute.Application.Lint.self,
        from: ["--fix", "--report", "/tmp/report.json"],
        initial: .init()
    )
    #expect(fixing.fix)
    #expect(fixing.report == "/tmp/report.json")

    #expect(throws: Command.Error.self) {
        _ = try Command.parse(
            Institute.Application.Lint.self,
            from: ["--repository", "swift-atoms/swift-geometry"],
            initial: .init()
        )
    }
}

@Test
func `rule codes lint is a verb of the institute command`() throws {
    let command = try Command.parse(
        Institute.Application.CLI.self,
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
        Institute.Application.Lint.self,
        from: ["--rules", "--kind", "test"],
        initial: .init()
    )
    #expect(listing.rules)
    #expect(listing.kind == "test")
    #expect(try Institute.Application.Lint.selection(rules: true, kind: "test", fix: false, report: "") == .test)
    #expect(try Institute.Application.Lint.selection(rules: true, kind: "", fix: false, report: "") == nil)
    #expect(try Institute.Application.Lint.selection(rules: false, kind: "", fix: true, report: "r.json") == nil)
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
    #expect(throws: Institute.Error.self) {
        _ = try Institute.Application.Lint.selection(rules: rules, kind: kind, fix: fix, report: report)
    }
}

@Test
func `lint --fix names each file it wrote, made, moved or removed, then each file it left`() {
    let lines = Institute.Application.Lint.lines(
        Institute.Source.Repaired(
            rewritten: ["Sources/A.swift"],
            created: ["Sources/B.swift"],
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
func `the files linted after a repair are those it left, made and moved to`() {
    let repaired = Institute.Source.Repaired(
        rewritten: ["Sources/A.swift"],
        created: ["Sources/B.swift"],
        deleted: ["Sources/C.swift"],
        moved: [.init(from: "Sources/D.swift", to: "Sources/E.swift")],
        declined: []
    )
    #expect(
        Institute.Application.Lint.paths(
            ["Package.swift", "Sources/A.swift", "Sources/C.swift", "Sources/D.swift"],
            after: repaired
        ) == ["Package.swift", "Sources/A.swift", "Sources/B.swift", "Sources/E.swift"]
    )
    #expect(
        Institute.Application.Lint.paths(["Sources/A.swift"], after: .init(rewritten: ["Sources/A.swift"], declined: []))
            == ["Sources/A.swift"]
    )
}

