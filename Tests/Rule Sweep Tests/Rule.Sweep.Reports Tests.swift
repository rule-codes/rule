#if Command
    import Cardinal
    import Git
    import Rule
    import Rule_Composition
    import Sweep
    import Testing

    @testable import Rule_Sweep

    @Suite struct `Rule.Sweep.Reports Tests` {
        let sha = Git.Object.ID(rawValue: "000000000000000000000000000000000000000a")!

        @Test func `the coverage line takes the package line's state and counts`() {
            let output = """
                {"target":"A","function":"f()","file":"Sources/A/A.swift","line":3,"count":0,"state":"never executed"}
                {"package":"A","state":"red","functions":40,"executed":37,"never executed":3,"absent":0,"lines":200,"lines executed":180,"tests passed":true}
                """
            let line = Rule.Sweep.Reports.coverage(name: "a", owner: "stack", sha: sha, status: 1, output: output, error: "")
            #expect(line.state == .red)
            #expect(line.detail == "3 of 40 functions never ran; 180 of 200 lines ran")
            let empty = Rule.Sweep.Reports.coverage(name: "a", owner: "stack", sha: sha, status: 0, output: #"{"package":"A","state":"empty","functions":0}"#, error: "")
            #expect(empty.state == .empty)
            #expect(empty.detail == "no public function")
            let excepted = Rule.Sweep.Reports.coverage(name: "a", owner: "stack", sha: sha, status: 0, output: #"{"package":"A","state":"excepted","functions":0}"#, error: "")
            #expect(excepted.state == .excepted)
        }

        @Test func `a package that does not build gives notrun, never a blank state`() {
            let output = """
                {"package":"A","state":"notbuilt","functions":0,"executed":0,"never executed":0,"absent":0,"lines":0,"lines executed":0}
                """
            let line = Rule.Sweep.Reports.coverage(name: "a", owner: "stack", sha: sha, status: 1, output: output, error: "notbuilt: A depends on b, which does not compile\n")
            #expect(line.state == .notrun)
            #expect(line.detail == "notbuilt: A depends on b, which does not compile")
        }

        @Test func `a build that fails gives notrun with the first compile error, never red with no function`() {
            let output = #"{"package":"A","state":"red","functions":0,"executed":0,"never executed":0,"lines":0,"lines executed":0,"tests passed":false}"#
            let error = "the tests gave no coverage record (swift test ended with 1)\n/w/A.swift:3:9: error: cannot find 'x' in scope\n/w/A.swift:4:9: error: second\n"
            let line = Rule.Sweep.Reports.coverage(name: "a", owner: "stack", sha: sha, status: 1, output: output, error: error)
            #expect(line.state == .notrun)
            #expect(line.detail == "/w/A.swift:3:9: error: cannot find 'x' in scope")
        }

        @Test func `failing tests of a package that builds keep their count`() {
            let output = #"{"package":"A","state":"red","functions":4,"executed":4,"never executed":0,"lines":20,"lines executed":20,"tests passed":false}"#
            let line = Rule.Sweep.Reports.coverage(name: "a", owner: "stack", sha: sha, status: 1, output: output, error: "")
            #expect(line.state == .red)
            #expect(line.detail == "0 of 4 functions never ran; 20 of 20 lines ran")
        }

        @Test func `the sweep's README check reads the interface read at the same head`() {
            let check = ["rule", "codes", "readme", "--repository", "stack/a", "--check", "--json"]
            #expect(Rule.Sweep.Reports.readme(rule: "rule", repository: .init(owner: "stack", name: "a"), interface: "/w/a.json") == check + ["--interface", "/w/a.json"])
            #expect(Rule.Sweep.Reports.readme(rule: "rule", repository: .init(owner: "stack", name: "a"), interface: nil) == check)
        }

        func readme(_ output: Swift.String, status: Swift.Int = 1) -> Sweep::Sweep.Readme {
            Rule.Sweep.Checks.readme(name: "a", owner: "stack", sha: sha, status: status, output: output, error: "")
        }

        @Test func `a README is red only once the generator had its turn, or where it cannot write`() {
            let output = #"{"state":"red","README-GENERATED":1,"README-INTERFACE-STALE":0,"README-NOTICE":0,"README-HANDWRITTEN":0,"handwritten":null}"#
            let red = readme(output)
            #expect(Rule.Sweep.Reports.writes(red, output: output))
            let pushed = Rule.Sweep.Reports.readme(red, after: .pushed(sha))
            #expect(pushed.check.state == .notrun)
            #expect(pushed.check.detail == "the generator wrote the README again, as 000000000; the next sweep judges it")
            #expect(pushed.findings == nil)
            #expect(Rule.Sweep.Reports.readme(red, after: .moved("main moved")).check.state == .notrun)
            let refused = Rule.Sweep.Reports.readme(red, after: .refused("no token"))
            #expect(refused.check.state == .red)
            #expect(refused.check.detail == "README-GENERATED 1; the generated README was not taken: no token")
            #expect(refused.findings?.generated == 1)
        }

        @Test func `a README with a person's text is red with that text, and is not written`() {
            let output = #"{"state":"red","README-GENERATED":1,"README-INTERFACE-STALE":0,"README-NOTICE":0,"README-HANDWRITTEN":1,"handwritten":"`## Limits`"}"#
            let red = readme(output)
            #expect(red.check.state == .red)
            #expect(red.check.detail == "README-GENERATED 1; the generator does not write `## Limits`")
            #expect(!Rule.Sweep.Reports.writes(red, output: output))
        }

        @Test func `a README without the interface of its head is not measured, and a fork's has nothing to judge`() {
            let stale = readme(#"{"state":"red","README-GENERATED":0,"README-INTERFACE-STALE":1,"README-NOTICE":0}"#)
            #expect(stale.check.state == .notrun)
            #expect(stale.check.detail == Rule.Sweep.Checks.unread)
            let red = readme(#"{"state":"red","README-GENERATED":1,"README-INTERFACE-STALE":0,"README-NOTICE":0}"#)
            #expect(Rule.Sweep.Reports.readme(red, read: .notrun) == .init(check: stale.check))
            #expect(Rule.Sweep.Reports.readme(red, read: .green) == red)
            let output = #"{"state":"empty","ground":"a fork","README-GENERATED":0,"README-INTERFACE-STALE":0,"README-NOTICE":0}"#
            let fork = readme(output, status: 0)
            #expect(fork.check.state == .empty)
            #expect(fork.check.detail == "a fork")
            #expect(!Rule.Sweep.Reports.writes(fork, output: output))
        }

        @Test func `a command that could not run gives notrun with its first error`() {
            let line = Rule.Sweep.Reports.conformances(name: "a", owner: "stack", sha: sha, status: 2, output: "", error: "\nrule codes conformances: Package.swift names no package\n")
            #expect(line.state == .notrun)
            #expect(line.detail == "rule codes conformances: Package.swift names no package")
            let silent = Rule.Sweep.Reports.coverage(name: "a", owner: "stack", sha: sha, status: 137, output: "", error: "")
            #expect(silent.detail == "rule codes coverage --json ended with 137")
        }

        @Test func `the laws line names each protocol without laws and each law no test ran, with its file`() {
            let output = """
                {"protocol":"A.Kept","file":"Sources/A/A.swift","laws":1,"state":"with laws"}
                {"protocol":"A.Bare","file":"Sources/A/A.swift","laws":0,"state":"without laws"}
                {"law":"A.Laws.idle(_:)","file":"Tests/Support/A.Laws.swift","count":0,"state":"never executed"}
                {"package":"a","state":"red","protocols":2,"without laws":1,"laws":1,"never executed":1,"absent":0}
                """
            let line = Rule.Sweep.Reports.laws(name: "a", owner: "stack", sha: sha, status: 1, output: output, error: "")
            #expect(line.state == .red)
            #expect(
                line.detail
                    == "1 of 2 protocols have no law function; 1 of 1 law functions never ran: A.Bare (Sources/A/A.swift), A.Laws.idle(_:) (Tests/Support/A.Laws.swift)"
            )
            let failed = Rule.Sweep.Reports.laws(name: "a", owner: "stack", sha: sha, status: 1, output: output, error: "", passed: false)
            #expect(failed.state == .notrun)
        }

        @Test func `a laws line with more findings than it holds says how many it leaves out`() {
            let bare = (0..<40).map { #"{"protocol":"A.Bare\#($0)","file":"Sources/A/A.Bare\#($0).swift","laws":0,"state":"without laws"}"# }
            let output = (bare + [#"{"package":"a","state":"red","protocols":40,"without laws":40,"laws":0,"never executed":0,"absent":0}"#]).joined(separator: "\n")
            let line = Rule.Sweep.Reports.laws(name: "a", owner: "stack", sha: sha, status: 1, output: output, error: "")
            #expect(line.detail.count <= 1000)
            #expect(line.detail.hasSuffix(" more"))
        }

        @Test func `a package without a protocol others can conform to does not apply`() {
            let output = #"{"package":"a","state":"empty","protocols":0,"without laws":0,"laws":0,"never executed":0,"absent":0}"#
            let line = Rule.Sweep.Reports.laws(name: "a", owner: "stack", sha: sha, status: 0, output: output, error: "")
            #expect(line.state == .empty)
            #expect(line.detail == "no public protocol that others can conform to")
        }

        @Test func `the conformances line counts the findings, and the interface line the last thing census said`() {
            let output = #"{"package":"A","state":"red","types":12,"possible and missing":2,"declared and inferred":1,"unknown":0,"absent":0}"#
            let line = Rule.Sweep.Reports.conformances(name: "a", owner: "stack", sha: sha, status: 1, output: output, error: "")
            #expect(line.detail == "12 types: 2 possible and missing, 1 declared and inferred, 0 not asked")
            let read = Rule.Sweep.Reports.interface(name: "a", owner: "stack", sha: sha, status: 0, error: "Building\nrule-codes/a: 41 symbols in 2 modules\n")
            #expect(read.state == .green)
            #expect(read.detail == "rule-codes/a: 41 symbols in 2 modules")
            #expect(Rule.Sweep.Reports.interface(name: "a", owner: "stack", sha: sha, status: 1, error: "").state == .notrun)
        }

        @Test func `the tests counted are those of the named packages and of every package below them`() {
            typealias Node = Rule.Composition.Plan.Node
            let nodes: [Node] = [
                .init(name: "a", kind: .atom, files: 1, dependencies: []),
                .init(name: "b", kind: .atom, files: 1, dependencies: ["a"]),
                .init(name: "c", kind: .atom, files: 1, dependencies: ["b"]),
                .init(name: "d", kind: .atom, files: 1, dependencies: ["a"]),
            ]
            #expect(Rule.Sweep.Reports.tested(["c"], in: nodes) == ["a", "b", "c"])
            #expect(Rule.Sweep.Reports.tested([], in: nodes).isEmpty)
        }

        @Test func `a device platform builds the scheme of the whole package, and admits a package for apple`() {
            let many = #"{"workspace":{"name":"a","schemes":["A","A Tests","a-Package"]}}"#
            #expect(Rule.Sweep.Device.scheme(listed: "Resolving packages\n" + many) == "a-Package")
            #expect(Rule.Sweep.Device.scheme(listed: #"{"workspace":{"schemes":["A"]}}"#) == "A")
            #expect(Rule.Sweep.Device.scheme(listed: #"{"workspace":{"schemes":["A","B"]}}"#) == nil)
            #expect(Rule.Sweep.Device.visionos.destination == "visionOS")
            typealias Node = Rule.Composition.Plan.Node
            let nodes: [Node] = [
                .init(name: "a", kind: .atom, files: 3, dependencies: []),
                .init(name: "b", kind: .atom, files: 3, dependencies: [], platforms: ["apple", "linux"]),
                .init(name: "c", kind: .atom, files: 3, dependencies: [], platforms: ["linux"]),
            ]
            let groups = Rule.Sweep.Groups(nodes: nodes, platform: "ios", budget: 100, most: 4)
            #expect(groups.parts.first?.tested == ["a", "b"])
            #expect(groups.excepted == [.init(name: "c", detail: "its inventory row names platforms without ios: linux")])
        }

        @Test func `several device platforms are one plan, and a package stays when one of them admits it`() {
            #expect(Rule.Sweep.Device.named("ios,watchos") == [.ios, .watchos])
            #expect(Rule.Sweep.Device.named("tvos") == [.tvos])
            for refused in ["", "ios,macos", "ios,ios", "ios,", "linux"] { #expect(Rule.Sweep.Device.named(refused).isEmpty) }
            typealias Node = Rule.Composition.Plan.Node
            let nodes: [Node] = [
                .init(name: "a", kind: .atom, files: 3, dependencies: [], platforms: ["watchos"]),
                .init(name: "c", kind: .atom, files: 3, dependencies: [], platforms: ["linux"]),
            ]
            let groups = Rule.Sweep.Groups(nodes: nodes, platform: "ios,watchos", budget: 100, most: 4)
            #expect(groups.parts.map(\.id) == ["devices-01", "excepted"])
            #expect(groups.parts.first?.tested == ["a"])
            #expect(groups.excepted.map(\.name) == ["c"])
        }
    }
#endif
