import JSON
import Rule
import Testing

@testable import Rule_Sweep

@Suite struct `Rule.Sweep.Harness Tests` {
    /// A measured lint with `forwarder` warnings and one note of the swift-linter.
    static func lint(forwarders: Int, bare: Int = 0, measured: Bool = true) throws -> Rule.Sweep.Lint {
        let findings = Array(repeating: #"{"severity": "warning", "rule": {"token": "forwarder"}}"#, count: forwarders)
            + Array(repeating: #"{"severity": "error", "rule": {"token": "bare"}}"#, count: bare)
            + [#"{"severity": "note", "rule": {"token": "prose"}}"#]
        let other = measured ? #"{"state": "clean"}"# : #"{"state": "unmeasured", "reasons": []}"#
        return Rule.Sweep.Lint(
            report: try JSON.parse(
                #"{"measurements": [{"engine": "swift-linter", "verdict": {"state": "findings", "findings": [\#(findings.joined(separator: ","))]}}, {"engine": "swiftlint", "verdict": \#(other)}]}"#
            )
        )
    }

    static func verdict(
        tool: String = "fix",
        before: Rule.Sweep.Lint,
        after: Rule.Sweep.Lint,
        changed: Bool = true,
        refused: Bool = false,
        interface: String = "",
        state: String = "green"
    ) -> Rule.Sweep.Harness.Verdict {
        .init(tool: tool, before: before, after: after, changed: changed, refused: refused, interface: interface, state: state, detail: "it fails")
    }

    @Test func `a change is kept when it built, every lint was measured, no rule rose and the count fell`() throws {
        let before = try Self.lint(forwarders: 3)
        let after = try Self.lint(forwarders: 1)
        let kept = Self.verdict(before: before, after: after, interface: "same")
        #expect(kept.verdict == "kept")
        #expect(kept.reason == "built and tested")
        let line = kept.line(name: "a", sha: "0a", tool: "fix", part: "harness-1", before: before, after: after, state: "green", interface: "same")
        #expect(
            line.serialize()
                == #"{"name":"a","sha":"0a","tool":"fix","part":"harness-1","verdict":"kept","reason":"built and tested","before":3,"after":1,"tried":1,"state":"green","rose":[],"api":"same","rules_before":{"swift-linter forwarder":3},"rules_after":{"swift-linter forwarder":1}}"#
        )
        #expect(Self.verdict(before: before, after: after, state: "excepted").reason == "built; its tests are an exception of the platform")
    }

    @Test func `the verdict's checks come in order, and a discarded change keeps the counts before it`() throws {
        let before = try Self.lint(forwarders: 3)
        let fewer = try Self.lint(forwarders: 1)
        #expect(Self.verdict(before: before, after: fewer, changed: false, refused: true).reason == "other repositories use it; retire needs the uses of the whole fleet")
        #expect(Self.verdict(before: before, after: before, changed: false).reason == "the tool changed nothing")
        #expect(Self.verdict(before: before, after: try Self.lint(forwarders: 1, measured: false)).reason == "a lint was not measured")
        #expect(Self.verdict(before: before, after: fewer, interface: "changed: func f() was removed").reason == "the public interface changed: func f() was removed")
        #expect(Self.verdict(before: before, after: fewer, interface: "not compared: error: no baseline").reason == "the public interface was not compared: error: no baseline")
        #expect(Self.verdict(before: before, after: fewer, state: "red").reason == "red: it fails")
        let rose = Self.verdict(before: before, after: try Self.lint(forwarders: 0, bare: 1))
        #expect(rose.reason == "a rule rose: swift-linter bare")
        #expect(rose.rose == ["swift-linter bare"])
        let same = Self.verdict(before: before, after: try Self.lint(forwarders: 3))
        #expect(same.reason == "the count did not fall")
        #expect(Self.verdict(tool: "rename", before: before, after: try Self.lint(forwarders: 3)).verdict == "kept")
        let line = same.line(name: "a", sha: "0a", tool: "fix", part: "p", before: before, after: before, state: "green", interface: "")
        #expect(Int(line["after"]) == 3)
    }

    @Test func `the uses of old names are the lines that name one, once, with their paths in this fleet`() {
        let text = """
            /tmp/runner/work/fleet/a/Sources/A/A.swift:3:5: warning: 'f()' is deprecated: renamed to 'g()'
            /tmp/runner/work/fleet/a/Sources/A/A.swift:3:5: warning: 'f()' is deprecated: renamed to 'g()'
            /Users/x/fleet/b/Sources/B/B.swift:9:1: warning: 'T' has been renamed to 'U'
            Compiling A A.swift
            """
        #expect(
            Rule.Sweep.Harness.uses(in: text, fleet: "/w/fleet") == [
                "/w/fleet/a/Sources/A/A.swift:3:5: warning: 'f()' is deprecated: renamed to 'g()'",
                "/w/fleet/b/Sources/B/B.swift:9:1: warning: 'T' has been renamed to 'U'",
            ]
        )
    }

    @Test func `a repository's errors are lowered only when each is an unused public import`() {
        let unused = """
            /w/fleet/a/Sources/A/A.swift:2:8: error: public import of 'B' was not used in public declarations or inlinable code [#UnusedImportAccess]
            /w/fleet/a/Sources/A/C.swift:1:8: error: public import of 'D' was not used in public declarations or inlinable code [#UnusedImportAccess]
            /w/fleet/b/Sources/B/B.swift:4:1: error: cannot find 'x' in scope
            """
        let places = Rule.Sweep.Harness.unusedImports(in: unused, of: "a")
        #expect(places?.map { "\($0.file):\($0.line)" } == ["a/Sources/A/A.swift:2", "a/Sources/A/C.swift:1"])
        #expect(Rule.Sweep.Harness.unusedImports(in: unused, of: "b") == nil)
        #expect(Rule.Sweep.Harness.unusedImports(in: unused, of: "c") == nil)
        #expect(Rule.Sweep.Harness.lowered("import A\n    public import B\npublic import C\n", line: 2) == "import A\n    import B\npublic import C\n")
        #expect(Rule.Sweep.Harness.lowered("import A\n", line: 1) == "import A\n")
        #expect(Rule.Sweep.Harness.lowered("import A\n", line: 9) == "import A\n")
    }

    @Test func `the API digester's output says whether the interface is the same, changed or not compared`() {
        #expect(Rule.Sweep.Harness.interface(exitedCleanly: true, output: "") == "same")
        #expect(
            Rule.Sweep.Harness.interface(
                exitedCleanly: false,
                output: "1 breaking change detected in A:\n  💔 API breakage: func f() has been removed\n"
            ) == "changed: func f() has been removed"
        )
        #expect(Rule.Sweep.Harness.interface(exitedCleanly: false, output: "warning: x\nerror: no such revision\n") == "not compared: error: no such revision")
    }
}
