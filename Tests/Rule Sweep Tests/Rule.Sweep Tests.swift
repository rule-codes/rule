#if Command
    import Git
    import JSON
    import Rule
    import Rule_Composition
    import Sweep
    import Testing

    @testable import Rule_Sweep

    @Suite struct `Rule.Sweep Tests` {
        typealias Node = Rule.Composition.Plan.Node

        let sha = Git.Object.ID(rawValue: "000000000000000000000000000000000000000a")!

        @Test func `the groups build the costliest package first, each in the lightest group, and except other platforms`() {
            let nodes: [Node] = [
                .init(name: "a", kind: .atom, files: 30, dependencies: []),
                .init(name: "b", kind: .atom, files: 10, dependencies: ["a"]),
                .init(name: "c", kind: .atom, files: 20, dependencies: []),
                .init(name: "d", kind: .standard, files: 5, dependencies: [], platforms: ["linux", "macos"]),
                .init(name: "e", kind: .standard, files: 5, dependencies: ["d"]),
            ]
            let groups = Rule.Sweep.Groups(nodes: nodes, platform: "windows", budget: 50, most: 40)
            #expect(
                groups.parts == [
                    .init(id: "windows-01", tested: ["b", "e"], members: ["a", "b", "d", "e"], files: 50),
                    .init(id: "windows-02", tested: ["a", "c"], members: ["a", "c"], files: 50),
                    .init(id: "excepted", tested: ["d"], members: [], files: 0),
                ]
            )
            #expect(groups.excepted == [.init(name: "d", detail: "its inventory row names platforms without windows: linux, macos")])
            let embedded = Rule.Sweep.Groups(
                nodes: nodes + [.init(name: "f", kind: .standard, files: 5, dependencies: [], target: "F")],
                platform: "embedded",
                budget: 1000,
                most: 1,
                tested: ["a", "c", "d", "e", "f"]
            )
            #expect(
                embedded.parts == [
                    .init(id: "embedded-01", tested: ["a", "c", "f"], members: ["a", "c", "f"], files: 55),
                    .init(id: "excepted", tested: ["d", "e"], members: [], files: 0),
                ]
            )
            #expect(
                embedded.excepted == [
                    .init(name: "d", detail: "its inventory row names platforms without embedded: linux, macos"),
                    .init(
                        name: "e",
                        detail: "Embedded applies to the atoms and to a package whose inventory row names it; this one has class standard and names it nowhere"
                    ),
                ]
            )
            let fork = Rule.Sweep.Groups(
                nodes: [.init(name: "g", kind: .init(name: "fork"), files: 5, dependencies: [])],
                platform: "embedded",
                budget: 1000,
                most: 1
            )
            #expect(fork.excepted.map(\.name) == ["g"])
            let atoms = Rule.Sweep.Groups(nodes: nodes, platform: "embedded", budget: 1000, most: 1, tested: ["a", "c"])
            #expect(
                atoms.json.serialize()
                    == #"{"parts":[{"id":"embedded-01","tested":["a","c"],"members":["a","c"],"files":50}],"excepted":[]}"#
            )
        }

        @Test func `the graph's node keeps its platforms, target and commit through JSON`() throws {
            let node = Node(
                name: "a",
                kind: .standard,
                files: 3,
                dependencies: ["b"],
                sha: Git.Object.ID(rawValue: "000000000000000000000000000000000000000a"),
                platforms: Node.platforms(" linux, 'macos'"),
                target: "A"
            )
            #expect(node.platforms == ["linux", "macos"])
            #expect(node.runs(on: "macos") && !node.runs(on: "windows"))
            #expect(Node(json: try JSON.parse(node.json.serialize())) == node)
        }

        @Test func `Embedded builds the regular targets that link no swift-syntax, through targets of its own package too`() throws {
            let dump = try JSON.parse(
                #"""
                {"targets": [
                  {"name": "Core", "type": "regular", "path": "Sources/Core", "dependencies": [{"byName": ["Macros", null]}]},
                  {"name": "Macros", "type": "macro", "dependencies": [{"product": ["SwiftSyntaxMacros", "swift-syntax", null, null]}]},
                  {"name": "Plugin Support", "type": "regular", "dependencies": [{"product": ["SwiftSyntax", "swift-syntax", null, null]}]},
                  {"name": "Through", "type": "regular", "dependencies": [{"target": ["Plugin Support", null]}]},
                  {"name": "Core Foundation Integration", "type": "regular", "dependencies": []},
                  {"name": "Core Test Support", "type": "regular", "dependencies": []},
                  {"name": "Helpers", "type": "regular", "path": "Tests/Helpers", "dependencies": []},
                  {"name": "Core Tests", "type": "test", "dependencies": []}
                ]}
                """#
            )
            #expect(Rule.Sweep.Embedded.targets(of: dump) == ["Core"])
            #expect(Rule.Sweep.Embedded.imports(test: "import Core\n@testable import Testing\n"))
            #expect(Rule.Sweep.Embedded.imports(test: "public import XCTest // old\n"))
            #expect(!Rule.Sweep.Embedded.imports(test: "import TestingSupport\n// import Testing\n"))
        }

        @Test func `Embedded runs each executable target whose name ends in Embedded Tests, and builds none as a library`() throws {
            let dump = try JSON.parse(
                #"""
                {"targets": [
                  {"name": "Core", "type": "regular", "path": "Sources/Core", "dependencies": []},
                  {"name": "Core Embedded Tests", "type": "executable", "path": "Tests/Core Embedded Tests", "dependencies": []},
                  {"name": "Core Fixture", "type": "executable", "path": "Tests/Core Fixture", "dependencies": []},
                  {"name": "Core Embedded Tests Support", "type": "regular", "path": "Sources/Support", "dependencies": []},
                  {"name": "Core Tests", "type": "test", "dependencies": []}
                ]}
                """#
            )
            #expect(Rule.Sweep.Embedded.programs(of: dump) == ["Core Embedded Tests"])
            #expect(Rule.Sweep.Embedded.targets(of: dump) == ["Core", "Core Embedded Tests Support"])
        }

        @Test func `Embedded links the platform libraries of POSIX where the toolchain has them, and nothing where it has none`() throws {
            let info = try JSON.parse(#"{"target": {"triple": "x86_64-unknown-linux-gnu"}, "paths": {"runtimeResourcePath": "/t/usr/lib/swift"}}"#)
            let directory = "/t/usr/lib/swift/embedded/x86_64-unknown-linux-gnu"
            let both = Rule.Sweep.Embedded.linking(info: info) { $0.hasPrefix(directory) }
            #expect(both == ["-L", directory, "-lswiftEmbeddedPlatformMultiThreadedPOSIX", "-lswiftEmbeddedPlatformPOSIX"])
            #expect(Rule.Sweep.Embedded.linking(info: info) { _ in false }.isEmpty)
            #expect(Rule.Sweep.Embedded.linking(info: .null) { _ in true }.isEmpty)
        }

        @Test func `the lint counts errors and warnings by tool, notes apart, rules with their severity, and silenced findings apart`() throws {
            let report = try JSON.parse(
                #"""
                {"measurements": [
                  {"engine": "swift-linter", "verdict": {"state": "findings", "findings": [
                    {"severity": "warning", "rule": {"token": "forwarder"}},
                    {"severity": "warning", "rule": {"token": "forwarder"}},
                    {"severity": "note", "rule": {"token": "prose"}},
                    {"identifier": "bare"}
                  ]}, "suppressions": [
                    {"severity": "warning", "rule": {"token": "raw concept"}},
                    {"severity": "warning", "rule": {"token": "raw concept"}}
                  ]},
                  {"engine": "swiftlint", "verdict": {"state": "clean"}},
                  {"engine": "swift-format", "verdict": {"state": "unmeasured", "reasons": [{"code": "tool", "detail": "not found"}]}}
                ]}
                """#
            )
            let lint = Rule.Sweep.Lint(report: report, root: "/w/lintfleet/a")
            #expect(lint.findings.map(\.tool) == ["swift-linter", "swiftlint"])
            #expect(lint.findings.map(\.count) == [3, 0])
            #expect(lint.notes.map(\.count) == [1, 0])
            #expect(lint.rules.map { "\($0.rule) \($0.severity) \($0.findings)" } == ["bare warning 1", "forwarder warning 2", "prose note 1", "raw concept suppressed 2"])
            #expect(lint.unmeasured == ["swift-format"])
            #expect(lint.reason == "swift-format: tool not found")
            #expect(!lint.complete)
            #expect(lint.counted == ["swift-linter bare": 1, "swift-linter forwarder": 2])
            let line = lint.line(name: "a", owner: "rule-works", sha: sha, source: 0, package: 1, first: "", packageFirst: "README", seconds: 4)
            #expect(line.owner == "rule-works")
            #expect(line.measured == false)
            #expect(line.findings == ["swift-linter": 3, "swiftlint": 0])
            #expect(line.unmeasured == 1)
            #expect(line.reason == "swift-format: tool not found")
        }

        @Test func `the lint keeps the sites of warnings and errors in order, inside the repository, and leaves notes and suppressions out`() throws {
            let report = try JSON.parse(
                #"""
                {"measurements": [
                  {"engine": "swift-linter", "verdict": {"state": "findings", "findings": [
                    {"severity": "warning", "rule": {"token": "forwarder"}, "fileID": "/w/lintfleet/a/Sources/B.swift", "line": "9", "column": "2", "message": "late"},
                    {"severity": "error", "rule": {"token": "forwarder"}, "fileID": "/w/lintfleet/a/Sources/A.swift", "line": "3", "column": "1", "message": "first"},
                    {"severity": "warning", "rule": {"token": "forwarder"}, "fileID": "/w/lintfleet/a/Sources/B.swift", "line": "10", "column": "1", "message": "later"},
                    {"severity": "note", "rule": {"token": "prose"}, "fileID": "/w/lintfleet/a/Sources/A.swift", "line": "1", "column": "1", "message": "a note"}
                  ]}, "suppressions": [
                    {"severity": "warning", "rule": {"token": "raw concept"}, "fileID": "/w/lintfleet/a/Sources/A.swift", "line": "2", "column": "1", "message": "silenced"}
                  ]},
                  {"engine": "swiftlint", "verdict": {"state": "clean"}}
                ]}
                """#
            )
            let lint = Rule.Sweep.Lint(report: report, root: "/w/lintfleet/a")
            let sites = lint.sites.map { "\($0.severity) \($0.file):\($0.line):\($0.column) \($0.message)" }
            #expect(sites == ["error Sources/A.swift:3:1 first", "warning Sources/B.swift:9:2 late", "warning Sources/B.swift:10:1 later"])
            let line = lint.line(name: "a", owner: "rule-codes", sha: sha, source: 0, package: 0, first: "", packageFirst: "", seconds: 1)
            let first = try #require(line.sites?.first)
            #expect(first.json.serialize() == #"{"tool":"swift-linter","rule":"forwarder","severity":"error","file":"Sources/A.swift","line":3,"column":1,"message":"first"}"#)
            let clean = Rule.Sweep.Lint(report: try JSON.parse(#"{"measurements": [{"engine": "swiftlint", "verdict": {"state": "clean"}}]}"#), root: "/w")
            #expect(clean.line(name: "a", owner: "o", sha: sha, source: 0, package: 0, first: "", packageFirst: "", seconds: 1).sites == [])
            #expect(Rule.Sweep.Lint.excepted(name: "a", owner: "o", sha: sha, detail: "x", package: 0, packageFirst: "").json["sites"].isNull)
            #expect(Rule.Sweep.Lint.unfetched(name: "a", owner: "o", sha: sha).json["sites"].isNull)
        }

        @Test func `the lint keeps at most the ceiling of sites per rule and severity, the first by file and line, and cuts a long message`() throws {
            let findings = (1...(Rule.Sweep.Lint.Site.ceiling + 5)).reversed().map { index in
                #"{"severity": "warning", "rule": {"token": "forwarder"}, "fileID": "/r/F.swift", "line": "\#(index)", "column": "1", "message": "\#(String(repeating: "m", count: 2_500))"}"#
            }
            let other = #"{"severity": "error", "rule": {"token": "forwarder"}, "fileID": "/r/F.swift", "line": "1", "column": "1", "message": "kept"}"#
            let report = try JSON.parse(#"{"measurements": [{"engine": "swift-linter", "verdict": {"state": "findings", "findings": ["# + (findings + [other]).joined(separator: ",") + "]}}]}")
            let lint = Rule.Sweep.Lint(report: report, root: "/r")
            let warnings = lint.sites.filter { $0.severity == "warning" }
            #expect(warnings.count == Rule.Sweep.Lint.Site.ceiling)
            #expect(warnings.first?.line == 1)
            #expect(warnings.last?.line == Rule.Sweep.Lint.Site.ceiling)
            #expect(warnings.allSatisfy { $0.message.count == Rule.Sweep.Lint.Site.longest })
            #expect(lint.sites.filter { $0.severity == "error" }.map(\.message) == ["kept"])
            #expect(lint.rules.first { $0.severity == "warning" }?.findings == Rule.Sweep.Lint.Site.ceiling + 5)
        }

        @Test func `an excepted repository is unmeasured with why, and keeps the status of its repository rules`() {
            let line = Rule.Sweep.Lint.excepted(name: "issues", owner: "rule-codes", sha: sha, detail: "excepted: per-issue", package: 1, packageFirst: "x")
            #expect(line.measured == false)
            #expect(line.json["findings"].isNull)
            #expect(line.reason == "excepted: per-issue")
            #expect(line.package == 1)
        }

        @Test func `the xUnit reading counts each module's test cases, failures and longest case`() {
            let report = """
                <testsuites><testsuite name="All">
                <testcase classname="ATests.Suite" name="one" time="1.6"></testcase>
                <testcase classname="ATests.Suite" name="two" time="0.2"><failure message="no"></failure></testcase>
                <testcase classname="BTests" name="three" time="0.1"/>
                </testsuite></testsuites>
                """
            let xunit = Rule.Sweep.XUnit(reports: [report])
            #expect(xunit.modules["ATests"] == .init(tests: 2, failed: 1, longest: 2))
            #expect(xunit.modules["BTests"] == .init(tests: 1, failed: 0, longest: 0))
        }

        @Test func `a test case with several failed expectations is counted once among the failed`() {
            let report = """
                <testsuites><testsuite name="All">
                <testcase classname="A.S" name="one"><failure message="a"></failure><failure message="b"></failure><error message="c"></error></testcase>
                <testcase classname="A.S" name="two"></testcase>
                </testsuite></testsuites>
                """
            #expect(Rule.Sweep.XUnit(reports: [report]).modules["A"] == .init(tests: 2, failed: 1, longest: 0))
        }
    }

    extension `Rule.Sweep Tests` {
        @Test func `a lint is owed where the head or the linter moved, and a relint owes every repository`() throws {
            let state = try JSON.parse(#"{"heads": {"a": "1", "b": "2"}, "lint": {"a": "1 r", "b": "2 old"}}"#)
            let choice = Rule.Sweep.Choice(heads: ["a": "1", "b": "2"], names: ["a", "b"], state: state, identity: "r")
            #expect(!choice.moved)
            #expect(choice.owed == ["b"])
            #expect(choice.json.serialize() == #"{"shards":[["b"]]}"#)
            let moved = Rule.Sweep.Choice(heads: ["a": "3", "b": "2"], names: ["a", "b"], state: state, identity: "r", relint: true)
            #expect(moved.moved)
            #expect(moved.owed == ["a", "b"])
            let many = Rule.Sweep.Choice(heads: [:], names: (0..<60).map { "n\($0)" }, state: .null, identity: "r")
            #expect(many.shards.count == 3)
            #expect(many.shards[1].first == "n1")
        }

        @Test func `a lint that read another id, or none, is owed again`() throws {
            let state = try JSON.parse(#"{"heads": {"a": "1", "b": "2", "c": "3"}, "lint": {"a": "1 lint:x", "b": "2 lint:old", "c": "3 5431a9bd9bfd4a6d50d8ae42b14b4bcc6ec0e588"}}"#)
            let choice = Rule.Sweep.Choice(heads: ["a": "1", "b": "2", "c": "3"], names: ["a", "b", "c"], state: state, identity: "lint:x")
            #expect(choice.owed == ["b", "c"])
        }

        @Test func `commits of rule that differ outside the lint code have the same lint id`() {
            let lint = "100644 blob aaaa\tSources/Rule Linter Rule Idiom/Rule.swift\n100644 blob bbbb\tSources/Source Linter/Rule.swift\n100644 blob cccc\tPackage.swift\n"
            let first = lint + "100644 blob 1111\tSources/Rule Command/Rule.Application.swift\n"
            let second = lint + "100644 blob 2222\tSources/Rule Sweep/Rule.Sweep.swift\n"
            let changed = "100644 blob dddd\tSources/Rule Linter Rule Idiom/Rule.swift\n100644 blob bbbb\tSources/Source Linter/Rule.swift\n100644 blob cccc\tPackage.swift\n"
            #expect(Rule.Sweep.Lint.Identity.id(listing: first) == Rule.Sweep.Lint.Identity.id(listing: second))
            #expect(Rule.Sweep.Lint.Identity.id(listing: first) != Rule.Sweep.Lint.Identity.id(listing: changed))
            #expect(Rule.Sweep.Lint.Identity.id(listing: first).hasPrefix("lint:"))
        }
    }

    extension `Rule.Sweep Tests` {
        @Test func `a count whose dependency does not compile is notbuilt, and a repository of other platforms is offplatform`() {
            let notbuilt = Rule.Sweep.Checks.allocations(
                name: "particles",
                owner: "stack",
                sha: sha,
                status: 1,
                output: #"{"package":"particles","state":"notbuilt","counted":0,"over":0,"not counted":0}"#,
                error: "it depends on picture, which does not compile\n/x/checkouts/picture/Sources/A.swift:1:1: error: no\n"
            )
            #expect(notbuilt.state == .notbuilt)
            #expect(notbuilt.detail == "it depends on picture, which does not compile")
            let apple = Rule.Sweep.Checks.offplatform(name: "mockup", owner: "stack", sha: sha, platforms: ["apple"], os: "linux")
            #expect(apple?.state == .offplatform)
            #expect(Rule.Sweep.Checks.offplatform(name: "mockup", owner: "stack", sha: sha, platforms: ["apple"], os: "macos") == nil)
            #expect(Rule.Sweep.Checks.offplatform(name: "kit", owner: "stack", sha: sha, platforms: [], os: "linux") == nil)
            #expect(Rule.Sweep.Checks.offplatform(name: "kit", owner: "stack", sha: sha, platforms: ["linux", "apple"], os: "linux") == nil)
        }

        @Test func `a count whose only uncounted declarations are the tool's failures is notrun`() {
            let output = """
                {"target":"Kit","call":"Kit.a()","count":0,"expected":0,"verdict":"held","written":"generated"}
                {"target":"Kit","call":"Kit.b()","count":0,"expected":0,"verdict":"held","written":"generated"}
                {"target":"Kit","call":"Kit.c()","count":1,"expected":1,"verdict":"held","written":"generated"}
                {"target":"Kit","declaration":"Kit.d()","reason":"its call printed no count","cause":"tool failed"}
                {"target":"Kit","declaration":"Kit.e()","reason":"its call printed no count","cause":"tool failed"}
                {"package":"kit","state":"notrun","counted":3,"over":0,"not counted":2}
                """
            let checked = Rule.Sweep.Checks.allocations(name: "kit", owner: "stack", sha: sha, status: 2, output: output, error: "")
            #expect(checked.state == .notrun)
            #expect(checked.detail.hasPrefix("the tool failed on 2 declarations (its call printed no count 2)"))
            #expect(checked.over == 0)
            #expect(checked.remaining == 0)
            #expect(checked.failed == 2)
            #expect(checked.lines.count == 5)
        }

        @Test func `a count keeps the growth lines of its calls and the calls it cannot size`() {
            let output = """
                {"target":"Kit","call":"Kit.a()","count":0,"expected":0,"verdict":"held","written":"generated"}
                {"target":"Kit","growth":"Kit.b(_:)","size":1024,"small":1,"large":1,"small bytes":8192,"large bytes":16384}
                {"target":"Kit","unmeasured":"Kit.c(_:)","reason":"no sample value"}
                {"package":"kit","state":"green","counted":1,"over":0,"not counted":0,"to count":0,"failed":0}
                """
            let checked = Rule.Sweep.Checks.allocations(name: "kit", owner: "stack", sha: sha, status: 0, output: output, error: "")
            #expect(checked.lines.count == 3)
            #expect(checked.state == .green)
        }

        @Test func `a count with a call over is red`() {
            let output = """
                {"target":"Kit","call":"Kit.a()","count":2,"expected":1,"verdict":"over","written":"generated"}
                {"target":"Kit","declaration":"Kit.d()","reason":"its call printed no count","cause":"tool failed"}
                {"package":"kit","state":"red","counted":1,"over":1,"not counted":1,"to count":0,"failed":1}
                """
            let checked = Rule.Sweep.Checks.allocations(name: "kit", owner: "stack", sha: sha, status: 1, output: output, error: "")
            #expect(checked.state == .red)
            #expect(checked.over == 1)
            #expect(checked.failed == 1)
        }

        @Test func `a count with no call over and a declaration to count by hand is green and keeps its line`() {
            let output = """
                {"target":"Kit","call":"Kit.a()","count":0,"expected":0,"verdict":"held","written":"generated"}
                {"target":"Kit","declaration":"Kit.run(_:)","reason":"no value for a parameter of type Kit.Handle","cause":"count by hand"}
                {"package":"kit","state":"green","counted":1,"over":0,"not counted":1,"to count":1,"failed":0}
                """
            let checked = Rule.Sweep.Checks.allocations(name: "kit", owner: "stack", sha: sha, status: 0, output: output, error: "")
            #expect(checked.state == .green)
            #expect(checked.detail == "1 calls counted, 0 over, 1 to count by hand, 0 the tool failed on")
            #expect(checked.remaining == 1)
            #expect(checked.lines.count == 2)
        }

        @Test func `a count of only declarations to count by hand is empty and says so`() {
            let output = """
                {"target":"Kit","declaration":"Kit.run(_:)","reason":"no value for a parameter of type Kit.Handle","cause":"count by hand"}
                {"package":"kit","state":"empty","counted":0,"over":0,"not counted":1,"to count":1,"failed":0}
                """
            let checked = Rule.Sweep.Checks.allocations(name: "kit", owner: "stack", sha: sha, status: 0, output: output, error: "")
            #expect(checked.state == .empty)
            #expect(
                checked.detail
                    == "no public call the tool can count; 0 calls counted, 0 over, 1 to count by hand, 0 the tool failed on"
            )
        }

        @Test func `a scratch package that does not build is notrun with the compiler's message`() {
            let checked = Rule.Sweep.Checks.allocations(
                name: "kit",
                owner: "stack",
                sha: sha,
                status: 2,
                output: #"{"package":"kit","state":"notrun","counted":0,"over":0,"not counted":0,"to count":0,"failed":0}"#,
                error: "/x/Tests/KitAllocations/KitAllocations.swift:3:1: error: no\n"
            )
            #expect(checked.state == .notrun)
            #expect(checked.detail == "/x/Tests/KitAllocations/KitAllocations.swift:3:1: error: no")
        }

        @Test func `the checks keep the count's lines and state, and a count that could not run is notrun`() throws {
            let output = """
                {"target":"Kit","call":"Kit.name()","count":2,"expected":1,"verdict":"over","written":"generated"}
                {"target":"Kit","declaration":"Kit.run(_:)","reason":"takes inout","cause":"count by hand"}
                {"package":"kit","state":"red","counted":1,"over":1,"not counted":1}
                """
            let red = Rule.Sweep.Checks.allocations(name: "kit", owner: "stack", sha: sha, status: 1, output: output, error: "")
            #expect(red.state == .red)
            #expect(red.detail == "1 calls counted, 1 over, 1 to count by hand, 0 the tool failed on")
            #expect(red.lines.count == 2)
            let empty = Rule.Sweep.Checks.allocations(
                name: "kit",
                owner: "stack",
                sha: sha,
                status: 0,
                output: #"{"package":"kit","state":"empty","counted":0,"over":0,"not counted":0}"#,
                error: ""
            )
            #expect(empty.state == .empty)
            #expect(empty.detail == "no public call")
            let excepted = Rule.Sweep.Checks.allocations(
                name: "kit",
                owner: "stack",
                sha: sha,
                status: 0,
                output: #"{"package":"kit","state":"excepted","counted":0,"over":0,"not counted":0}"#,
                error: ""
            )
            #expect(excepted.state == .excepted)
            let elsewhere = Rule.Sweep.Checks.allocations(
                name: "kit",
                owner: "stack",
                sha: sha,
                status: 0,
                output: #"{"package":"kit","state":"empty","counted":0,"over":0,"not counted":0,"absent":12}"#,
                error: ""
            )
            #expect(elsewhere.detail == "no public call on the platform of the count, 12 on others")
            let stopped = Rule.Sweep.Checks.allocations(name: "kit", owner: "stack", sha: sha, status: 2, output: "", error: "\nPackage.swift names no package\n")
            #expect(stopped.state == .notrun)
            #expect(stopped.detail == "Package.swift names no package")
            #expect(Rule.Sweep.Checks.validate(name: "kit", owner: "stack", sha: sha, status: 0, output: "").state == .green)
            #expect(Rule.Sweep.Checks.validate(name: "kit", owner: "stack", sha: sha, status: 1, output: "a finding\n").detail == "a finding")
            #expect(Rule.Sweep.Checks.validate(name: "kit", owner: "stack", sha: sha, status: 2, output: "").state == .notrun)
            let green = Rule.Sweep.Checks.readme(
                name: "pair",
                owner: "stack",
                sha: sha,
                status: 0,
                output: #"{"package":"rule-codes/pair","state":"green","README-GENERATED":0,"README-INTERFACE-STALE":0,"README-NOTICE":0}"#,
                error: ""
            )
            #expect(green.check.state == .green)
            let found = Rule.Sweep.Checks.readme(
                name: "sql",
                owner: "stack",
                sha: sha,
                status: 1,
                output: #"{"package":"rule-codes/sql","state":"red","README-GENERATED":1,"README-INTERFACE-STALE":0,"README-NOTICE":0}"#,
                error: ""
            )
            #expect(found.check.state == .red)
            #expect(found.check.detail == "README-GENERATED 1")
            #expect(found.findings?.generated == 1)
            #expect(Rule.Sweep.Checks.readme(name: "kit", owner: "stack", sha: sha, status: 2, output: "", error: "no Package.swift\n").check.detail == "no Package.swift")
            #expect(Rule.Sweep.Choice.shards((0..<30).map { "n\($0)" }).count == 2)
            let counted = Rule.Sweep.Checks.hops(
                name: "kit",
                owner: "stack",
                sha: sha,
                status: 0,
                output: #"{"package":"kit","functions":9,"switches":3,"spawns":1,"unknown":2,"neither":3}"#,
                error: ""
            )
            #expect(counted.check.state == .green)
            #expect(counted.check.detail == "3 of 9 functions can change executor")
            #expect(counted.counts?.neither == 3)
            let unread = Rule.Sweep.Checks.hops(name: "kit", owner: "stack", sha: sha, status: 2, output: "", error: "no release object files\n")
            #expect(unread.check.state == .notrun)
            #expect(unread.check.detail == "no release object files")
            let heads = ["a": "1", "b": "2", "c": "3"]
            let dependencies = ["a": ["b"], "b": ["c"], "c": []]
            let first = Rule.Sweep.Choice.Count(heads: heads, names: ["a", "b", "c"], dependencies: dependencies, state: .null, toolchain: "Xcode 27.2")
            #expect(first.owed == ["a", "b", "c"])
            let state = JSON.object([("hops", .object(first.keys.map { ($0.key, .string($0.value)) }))])
            let same = Rule.Sweep.Choice.Count(heads: heads, names: ["a", "b", "c"], dependencies: dependencies, state: state, toolchain: "Xcode 27.2")
            #expect(same.owed.isEmpty)
            var moved = heads
            moved["c"] = "4"
            let below = Rule.Sweep.Choice.Count(heads: moved, names: ["a", "b", "c"], dependencies: dependencies, state: state, toolchain: "Xcode 27.2")
            #expect(below.owed == ["a", "b", "c"])
            let newer = Rule.Sweep.Choice.Count(heads: heads, names: ["a", "b", "c"], dependencies: dependencies, state: state, toolchain: "Xcode 27.3")
            #expect(newer.owed == ["a", "b", "c"])
            moved = heads
            moved["a"] = "5"
            #expect(Rule.Sweep.Choice.Count(heads: moved, names: ["a", "b", "c"], dependencies: dependencies, state: state, toolchain: "Xcode 27.2").owed == ["a"])
            let other = Rule.Sweep.Checks.hops(
                name: "kit",
                owner: "stack",
                sha: sha,
                status: 0,
                output: #"{"package":"other","functions":1,"switches":0,"spawns":0,"unknown":0,"neither":1}"#,
                error: ""
            )
            #expect(other.check.state == .notrun)
            let both = Rule.Sweep.Choice.Count(heads: heads, names: ["a", "b", "c"], dependencies: dependencies, state: state, toolchain: "Xcode 27.2", under: ["hidden", "hops"])
            #expect(both.owed == ["a", "b", "c"])
            let settled = JSON.object(["hidden", "hops"].map { ($0, .object(first.keys.map { ($0.key, .string($0.value)) })) })
            #expect(Rule.Sweep.Choice.Count(heads: heads, names: ["a", "b", "c"], dependencies: dependencies, state: settled, toolchain: "Xcode 27.2", under: ["hidden", "hops"]).owed.isEmpty)
        }

        @Test func `a hidden-dependency count keeps the package's counts and its entries`() {
            let output = #"""
                {"package":"kit","functions":9,"hidden":4,"unknown":2,"clean":3,"task local":1,"global":2,"clock":1,"random":0,"environment":0,"files":1,"network":0,"processes":0}
                {"function":"Kit.now()","sources":["clock"],"lines":["Sources/Kit/Kit.swift:4"]}
                """#
            let counted = Rule.Sweep.Checks.hidden(name: "kit", owner: "stack", sha: sha, status: 0, output: output, error: "")
            #expect(counted.check.state == .green)
            #expect(counted.check.detail == "4 of 9 functions read state they are not given, 2 could not be followed")
            #expect(counted.counts?.global == 2)
            #expect(counted.entries.map(\.function) == ["Kit.now()"])
            let partial = Rule.Sweep.Checks.hidden(name: "kit", owner: "stack", sha: sha, status: 0, output: #"{"package":"kit","functions":9,"hidden":4}"#, error: "")
            #expect(partial.check.state == .notrun)
            let unread = Rule.Sweep.Checks.hidden(name: "kit", owner: "stack", sha: sha, status: 2, output: "", error: "not built in release\n")
            #expect(unread.check.detail == "not built in release")
        }

        @Test func `a package that marks a secret is red on a leak, and one that marks none keeps its count`() {
            let output = #"{"package":"kit","functions":9,"hidden":4,"unknown":2,"clean":3,"task local":1,"global":2,"clock":1,"random":0,"environment":0,"files":1,"network":0,"processes":0}"#
            let counted = Rule.Sweep.Checks.hidden(name: "kit", owner: "stack", sha: sha, status: 0, output: output, error: "")
            func joined(_ status: Swift.Int, marked: Swift.Int, leaks: Swift.Int) -> (state: Sweep.State, detail: Swift.String) {
                let output = #"{"package":"kit","marked":\#(marked),"leaks":\#(leaks),"unknown":0,"traps":0,"releases":1,"clean":0}"#
                let check = Rule.Sweep.Checks.secrets(counted, name: "kit", status: status, output: output, error: "").check
                return (check.state, check.detail)
            }
            #expect(joined(0, marked: 0, leaks: 0) == (.green, counted.check.detail))
            #expect(joined(0, marked: 1, leaks: 0).state == .green)
            let leaking = joined(1, marked: 1, leaks: 2)
            #expect(leaking.state == .red)
            #expect(leaking.detail.hasSuffix("1 functions take a secret: 2 steps depend on it, 0 unknown (rule codes secrets)"))
            let unread = Rule.Sweep.Checks.secrets(counted, name: "kit", status: 2, output: "", error: "cannot read the object files\n")
            #expect(unread.check.state == .notrun)
        }

        @Test func `a sweep after a push tests the moved repositories and every repository that depends on them`() {
            let heads = ["a": "1", "b": "2", "c": "3", "d": "4"]
            let dependencies = ["a": ["b"], "b": ["c"], "c": [], "d": []]
            let names = ["c", "b", "d", "a"]
            let none = Rule.Sweep.Choice.Tested(heads: heads, names: names, dependencies: dependencies, state: .null)
            #expect(none.names == nil)
            let state = JSON.object([("heads", .object(heads.map { ($0.key, .string($0.value)) }))])
            #expect(Rule.Sweep.Choice.Tested(heads: heads, names: names, dependencies: dependencies, state: state).names == [])
            var moved = heads
            moved["c"] = "5"
            #expect(Rule.Sweep.Choice.Tested(heads: moved, names: names, dependencies: dependencies, state: state).names == ["c", "b", "a"])
            moved = heads
            moved["b"] = "6"
            moved["e"] = "7"
            let added = Rule.Sweep.Choice.Tested(heads: moved, names: names + ["e"], dependencies: dependencies, state: state)
            #expect(added.names == ["b", "a", "e"])
        }

        @Test func `the linux-default sweep builds a package that runs on Linux and excepts one that names other platforms`() {
            let nodes: [Node] = [
                .init(name: "a", kind: .atom, files: 3, dependencies: []),
                .init(name: "b", kind: .standard, files: 3, dependencies: ["a"], platforms: ["linux", "macos"]),
                .init(name: "c", kind: .standard, files: 3, dependencies: [], platforms: ["macos"]),
            ]
            let groups = Rule.Sweep.Groups(nodes: nodes, platform: Rule.Sweep.defaults, budget: 100, most: 1)
            #expect(groups.parts.first?.id == "linux-default-01")
            #expect(groups.parts.first?.tested == ["a", "b"])
            #expect(groups.excepted == [.init(name: "c", detail: "its inventory row names platforms without linux-default: macos")])
        }
    }
#endif
