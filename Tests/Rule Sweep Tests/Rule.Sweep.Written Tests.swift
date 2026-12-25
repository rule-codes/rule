#if Command
    import Byte
    import Git
    import JSON
    import Path
    import Rule
    import Sweep
    import Testing

    @testable import Rule_Sweep

    @Suite struct `Rule.Sweep.Written Tests` {
        let sha = Git.Object.ID(rawValue: "000000000000000000000000000000000000000a")!

        func record() throws -> Sweep::Sweep.Record {
            let report = try JSON.parse(
                #"{"measurements": [{"engine": "swiftlint", "verdict": {"state": "findings", "findings": [{"severity": "warning", "fileID": "/w/a/Sources/A.swift", "line": "3", "column": "1", "message": "m", "rule": {"token": "todo"}}]}}]}"#
            )
            let hops = #"{"package":"a","functions":9,"switches":3,"spawns":1,"unknown":2,"neither":3}"#
            let hidden = """
                {"package":"a","functions":9,"hidden":4,"unknown":1,"clean":4,"task local":1,"global":2,"clock":1,"random":0,"environment":0,"files":0,"network":0,"processes":0}
                {"function":"A.now()","sources":["clock"],"lines":["Sources/A.swift:4"]}
                """
            let allocations = """
                {"target":"A","call":"A.f()","count":0,"expected":0,"verdict":"held","written":"generated"}
                {"target":"A","declaration":"A.g()","reason":"generic","cause":"count by hand"}
                {"package":"a","state":"green","counted":1,"over":0}
                """
            let readme = #"{"package":"a","state":"red","README-GENERATED":1,"README-INTERFACE-STALE":0,"README-NOTICE":0}"#
            return .init(
                header: .init(
                    platform: "linux",
                    run: "r",
                    started: "",
                    finished: "2026-01-02T04:05:06Z",
                    partial: false,
                    scope: "whole",
                    tested: [],
                    rule: "",
                    swift: "",
                    image: "",
                    jobs: [],
                    counts: [:],
                    heads: [:],
                    parts: []
                ),
                lint: [
                    .read(
                        Rule.Sweep.Lint(report: report, root: "/w/a").line(name: "a", owner: "stack", sha: sha, source: 1, package: 0, first: "", packageFirst: "", seconds: 1)
                    ),
                    .left(Rule.Sweep.Lint.unfetched(name: "b", owner: "stack", sha: sha)),
                    .left(Rule.Sweep.Lint.excepted(name: "c", owner: "stack", sha: sha, detail: "excepted", package: 0, packageFirst: "")),
                ],
                allocations: [Rule.Sweep.Checks.allocations(name: "a", owner: "stack", sha: sha, status: 0, output: allocations, error: "")],
                validate: [Rule.Sweep.Checks.validate(name: "a", owner: "stack", sha: sha, status: 0, output: "")],
                hops: [Rule.Sweep.Checks.hops(name: "a", owner: "stack", sha: sha, status: 0, output: hops, error: "")],
                hidden: [Rule.Sweep.Checks.hidden(name: "a", owner: "stack", sha: sha, status: 0, output: hidden, error: "")],
                readme: [Rule.Sweep.Checks.readme(name: "a", owner: "stack", sha: sha, status: 1, output: readme, error: "")],
                interface: [Rule.Sweep.Reports.interface(name: "a", owner: "stack", sha: sha, status: 0, error: "1 symbol")]
            )
        }

        func read(_ text: Swift.String) throws(JSON.Error) -> [Sweep::Sweep.Record.Line] {
            var lines: [Sweep::Sweep.Record.Line] = []
            let bytes = text.utf8.map { Byte($0) }
            do throws(Sweep::Sweep.Record.Failure<Never>) {
                try Sweep::Sweep.Record.read(bytes.span) { (line: Sweep::Sweep.Record.Line) throws(Never) in lines.append(line) }
            } catch {
                guard case .document(let failure) = error else { return lines }
                throw failure
            }
            return lines
        }

        @Test func `what rule writes of each check is read back from the record of the sweep`() throws {
            let record = try self.record()
            #expect(record.allocations[0].lines.count == 2 && record.hidden[0].entries.count == 1 && record.hops[0].counts != nil && record.readme[0].findings != nil)
            var lines = record.lint.map(Sweep::Sweep.Record.Line.lint) + record.allocations.map(Sweep::Sweep.Record.Line.allocations)
            lines += [.check(.validate, record.validate[0]), .hops(record.hops[0]), .hidden(record.hidden[0])]
            lines += [.check(.readme, record.readme[0].check), .check(.interface, record.interface[0])]
            #expect(try read(record.json.serialize()) == lines)
        }

        @Test(arguments: ["verdict", "cause", "switches", "task local", "README-GENERATED", "source_status", "severity", "owner"])
        func `a record of rule with a renamed key is refused with the key's name`(_ key: Swift.String) throws {
            let text = try record().json.serialize().replacing("\"\(key)\":", with: "\"renamed\":")
            let error = try #require(throws: JSON.Error.self) { try read(text) }
            #expect(error.cause == .missingKey(key))
        }

        @Test func `a loosened expectation is written with the name and owner of its repository first`() throws {
            let finding = Rule.Sweep.Expectations.Finding(commit: sha, file: "Tests/A.swift", line: 4, kind: .known, test: "adds", named: true)
            #expect(
                try finding.loosening(name: "a", owner: "o").json.serialize()
                    == #"{"name":"a","owner":"o","commit":"000000000000000000000000000000000000000a","file":"Tests/A.swift","line":4,"kind":"known issue","test":"adds","named":true}"#
            )
            let nowhere = Rule.Sweep.Expectations.Finding(commit: sha, file: "/Tests/A.swift", line: 4, kind: .known, test: "adds", named: true)
            #expect(throws: Rule.Error.self) { try nowhere.loosening(name: "a", owner: "o") }
        }
    }
#endif
