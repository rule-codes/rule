#if Command
    import Tagged
    import Git
    import Rule
    import Rule_Counted
    import Testing

    @testable import Rule_Command

    @Suite
    struct `Rule.Application.Allocations Tests` {
        static let library = Rule.Counted.Manifest.Library(product: "Kit", target: "Kit", path: "Sources/Kit")

        static func counting(_ source: Swift.String, recorded: Swift.Set<Swift.String>) -> Rule.Application.Allocations.Counting {
            .init(
                library: library,
                declarations: Rule.Counted.declarations(in: source),
                types: Rule.Counted.types(in: source),
                written: ["Tests/Allocations/Kit/Picker.swift"],
                recorded: recorded
            )
        }

        @Test
        func `a hand-written record in plain form for init(selected:) replaces the generated call`() {
            let source = """
                public struct Picker {
                    public init(selected: Int) {}
                }
                """
            let generated = Self.counting(source, recorded: [])
            #expect(generated.plan.calls.map(\.declaration) == ["Picker.init(selected:)"])
            var counting = Self.counting(source, recorded: ["`Picker`.init(selected:)"])
            #expect(counting.plan.calls.isEmpty)
            #expect(counting.byHand == ["Picker.init(selected:)"])
            counting.take(counted: ["`Picker`.init(selected:)": 0], expected: ["`Picker`.init(selected:)": 0])
            #expect(counting.results.map(\.call) == ["Picker.init(selected:)"])
            #expect(counting.results.map(\.byHand) == [true])
            #expect(counting.uncounted.isEmpty)
        }

        @Test
        func `two overloads of one name give two entries`() {
            let source = """
                public struct Picker {
                    public init(selected: Int) {}
                    public init(selected: Bool) {}
                }
                """
            var counting = Self.counting(source, recorded: ["Picker.init(selected: Swift.Bool)"])
            let calls = counting.plan.calls
            #expect(calls.map(\.declaration) == ["Picker.init(selected: Int)"])
            var counted = ["Picker.init(selected: Swift.Bool)": 0]
            for call in calls { counted[call.test] = 0 }
            counting.take(counted: counted, expected: [:])
            #expect(counting.results.map(\.call).sorted() == ["Picker.init(selected: Bool)", "Picker.init(selected: Int)"])
            #expect(counting.uncounted.isEmpty)
        }

        @Test
        func `a count is red only with a call over, and declarations to count by hand change no state`() {
            var tally = Rule.Application.Allocations.Tally()
            tally.hand = 2
            #expect(tally.verdict(.ran) == "empty")
            tally.counted = 3
            #expect(tally.verdict(.ran) == "green")
            #expect(tally.verdict(.stopped("the hand-written counted call \"a\" stopped the run")) == "red")
            tally.over = 1
            #expect(tally.verdict(.ran) == "red")
            #expect(tally.verdict(.stopped("the hand-written counted call \"a\" stopped the run")) == "red")
        }

        @Test
        func `a hand-written file that does not compile makes the count red and names the error`() {
            var counting = Self.counting("public enum Kit { public static func size() -> Int { 0 } }", recorded: ["Kit.size()"])
            counting.broken = "Tests/Allocations/Kit/Size.swift:5:12: error: cannot find 'sise' in scope"
            #expect(counting.uncounted.map(\.reason) == ["its hand-written file does not compile"])
            var tally = Rule.Application.Allocations.Tally()
            tally.counted = 3
            tally.unwritten = counting.failures
            #expect(tally.verdict(.ran) == "red")
            #expect(tally.unwritten.first?.contains("Size.swift:5:12: error: cannot find 'sise'") == true)
        }

        @Test
        func `a hand-written call that prints no count makes the count red and names the call`() {
            let counting = Self.counting("public enum Kit { public static func size() -> Int { 0 } }", recorded: ["Kit.size()"])
            #expect(counting.uncounted.map(\.reason) == ["its hand-written call printed no count"])
            #expect(counting.failures == ["the hand-written counted call for Kit.size() printed no count"])
            var tally = Rule.Application.Allocations.Tally()
            tally.unwritten = counting.failures
            #expect(tally.verdict(.ran) == "red")
        }

        @Test
        func `a declaration without a hand-written call is no failure`() {
            let counting = Self.counting("public enum Kit { public static func run(_ value: inout Int) {} }", recorded: [])
            #expect(counting.failures.isEmpty)
            #expect(counting.uncounted.allSatisfy { Rule::Rule.Counted.Refusal.Cause(reason: $0.reason) != .written })
        }

        @Test
        func `the summary line of a count holds the counted commit`() {
            var tally = Rule.Application.Allocations.Tally()
            tally.counted = 3
            let pushed = Rule.Application.Allocations.Revision(commit: "3c905cd1", uncommitted: nil)
            #expect(tally.summary(.ran, package: "kit", revision: pushed).hasSuffix("; kit at 3c905cd1"))
            let local = Rule.Application.Allocations.Revision(commit: "3c905cd1", uncommitted: true)
            #expect(tally.summary(.ran, package: "kit", revision: local).hasSuffix("; kit at 3c905cd1 with uncommitted changes"))
            let line = Rule.Application.Allocations.line(
                target: "Kit",
                call: "Picker.init(selected:)",
                count: 0,
                expected: 0,
                byHand: false,
                revision: local
            )
            #expect(line.contains("\"commit\":\"3c905cd1\""))
            #expect(line.contains("\"uncommitted\":true"))
        }

        @Test
        func `the pushed head is read from the scratch package's pin`() {
            let resolved = """
                {"pins": [
                  {"identity": "benchmark", "kind": "remoteSourceControl", "state": {"branch": "main", "revision": "aaa"}},
                  {"identity": "kit", "kind": "remoteSourceControl", "state": {"branch": "main", "revision": "bbb"}}
                ], "version": 3}
                """
            #expect(Rule.Application.Allocations.Revision.pinned(resolved, identity: "kit")?.commit == "bbb")
            #expect(Rule.Application.Allocations.Revision.pinned(resolved, identity: "form") == nil)
        }
    }

    extension `Rule.Application.Allocations Tests` {
        @Test
        func `a module that an own target passes on is learned through that target`() {
            let targets = [
                "Kit": ["public import Kit_Core\n"],
                "Kit Core": ["@_exported public import Lower\nimport Hidden\n"],
                "Kit Other": ["public import Unreached\n"],
            ]

            #expect(Rule.Application.Allocations.passed(through: ["Kit_Core"], among: targets) == ["Lower"])
            #expect(Rule.Application.Allocations.passed(through: ["Kit"], among: targets) == ["Lower"])
        }
    }
#endif
