#if Command
    import File_System
    import JSON
    import Rule
    import Sweep
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Settle {
        @Suite struct Test {
            @Test
            func `a red that turns green in the next run on the same content stays red, and an aside run is not kept`() throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-settle-tests", key: "", suffix: "")
                let work = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-settle-"))"
                defer { Rule.Application.Sweep.remove(work) }
                try Rule.Application.Compose.make(work)
                let file = "\(work)/results-linux-1.jsonl"
                func write(_ state: Sweep::Sweep.State, _ attempt: Sweep::Sweep.Attempt) throws {
                    let result = Sweep::Sweep.Result(
                        name: "alpha",
                        owner: "stack",
                        state: state,
                        detail: "",
                        part: "linux-1",
                        tests: 1,
                        passed: 1,
                        measurement: .init(content: "c", beneath: [:], outside: [:], compiler: "s", machine: "m", check: "k"),
                        attempts: [attempt]
                    )
                    try Rule.Application.Compose.write(result.json.serialize() + "\n", at: file)
                }
                let settle = Rule.Application.Sweep.Settle(work: work, sweeps: "\(work)/sweeps", platform: "linux")
                let aside = Rule.Application.Sweep.Settle(work: work, sweeps: "\(work)/sweeps", platform: "linux", aside: true)
                try write(.red, .init(kind: .failed, detail: "", tests: ["A/a()"]))
                #expect(try aside.settle() == nil)
                #expect(try Rule.Application.Sweep.lines("\(work)/sweeps/attempts/linux.jsonl").isEmpty)
                #expect(try settle.settle() == nil)
                try write(.green, .init(kind: .passed, detail: ""))
                #expect(try settle.settle() == nil)
                let settled = try Sweep::Sweep.Result(json: Rule.Application.Sweep.lines(file)[0])
                #expect(settled.state == .red)
                #expect(settled.unstable == ["A/a()"])
            }
        }
    }
#endif
