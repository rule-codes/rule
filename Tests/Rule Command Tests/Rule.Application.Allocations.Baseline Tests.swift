#if Command
    import Cardinal
    import Git
    import JSON
    import Rule
    import Rule_Counted
    import Sweep
    import Testing

    @testable import Rule_Command

    @Suite
    struct `Rule.Application.Allocations.Baseline Tests` {
        static let original = Rule.Counted.Baseline(
            commit: Git.Object.ID(rawValue: "b23bb44000000000000000000000000000000000"),
            counts: [
                .init(target: "Kit", call: "equal()"): 6,
                .init(target: "Kit", call: "more()"): 6,
                .init(target: "Kit", call: "fewer()"): 6,
            ],
            reasons: [.init(target: "Kit", call: "refused()"): "the compiler refused it"]
        )

        static func judged(_ call: Swift.String, _ count: Swift.Int, in baseline: Rule.Counted.Baseline?) -> Swift.Bool {
            Rule.Counted.Original.holds(count: count, expected: 0, original: baseline?.original(of: .init(target: "Kit", call: call)))
        }

        @Test
        func `a fork's call holds at the original's count or below it, and is over by one more`() {
            #expect(Self.judged("equal()", 6, in: Self.original))
            #expect(!Self.judged("more()", 7, in: Self.original))
            #expect(Self.judged("fewer()", 5, in: Self.original))
        }

        @Test
        func `a call the original lacks or did not count is held to zero and named`() {
            #expect(Self.original.original(of: .init(target: "Kit", call: "new()")) == .lacks)
            #expect(!Self.judged("new()", 1, in: Self.original))
            #expect(Self.judged("new()", 0, in: Self.original))
            #expect(Self.original.original(of: .init(target: "Kit", call: "refused()")) == .uncounted("the compiler refused it"))
            #expect(!Self.judged("refused()", 1, in: Self.original))
            let gone = Rule.Counted.Baseline(commit: nil, unavailable: "it does not build")
            #expect(gone.original(of: .init(target: "Kit", call: "equal()")) == .uncounted("it does not build"))
            #expect(!Self.judged("equal()", 6, in: gone))
        }

        @Test
        func `a package that is no fork is held to zero`() {
            #expect(!Self.judged("equal()", 6, in: nil))
            #expect(Self.judged("equal()", 0, in: nil))
        }

        @Test
        func `a line shows both numbers`() {
            let line = Rule.Application.Allocations.line(
                target: "Kit",
                call: "equal()",
                count: 6,
                expected: 0,
                byHand: false,
                original: .counted(6)
            )
            #expect(line.contains("\"original\":6"))
            #expect(line.contains("\"expected\":6"))
            #expect(line.contains("\"held\""))
        }

        @Test
        func `the sweep reads a line that names the original`() throws {
            let line = Rule.Application.Allocations.line(target: "Kit", call: "more()", count: 7, expected: 0, byHand: false, original: .counted(6))
            guard case .count(let read) = try Sweep.Allocations.Line(json: try JSON.parse(line)) else {
                Issue.record("not a count: \(line)")
                return
            }
            #expect(read.verdict == "over")
            #expect("\(read.expected)" == "6")
        }

        @Test
        func `the original's counts are kept and read back`() {
            let read = Rule.Counted.Baseline(kept: Self.original.kept, commit: Self.original.commit)
            #expect(read == Self.original)
        }
    }
#endif
