#if Command
    import Foundation
    import Git
    import Git_Client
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

            let kept = try String(contentsOf: URL(fileURLWithPath: root + "/" + file), encoding: .utf8)
            try write("import Testing\n")
            try client.add(at: directory)
            let emptied = try client.commit(message: "Empty the tests", at: directory)
            try write(kept)
            try client.add(at: directory)
            let restored = try client.commit(message: "Put them back", at: directory)
            #expect(try Rule.Sweep.Expectations.reading(in: directory, after: named, through: emptied).findings().map(\.kind) == [.test, .test])
            #expect(try Rule.Sweep.Expectations.reading(in: directory, after: named, through: restored).findings() == [])
            let removal = try Rule.Sweep.Expectations.reading(in: directory, after: named, through: emptied)
            let arrival = try Rule.Sweep.Expectations.reading(in: directory, after: emptied, through: restored)
            #expect(Rule.Sweep.Expectations.Reading.findings(of: [removal, arrival]) == [[], []])

            let findings = try Rule.Sweep.Expectations.reading(in: directory, after: start, through: named).findings()
            #expect(
                findings == [
                    .init(commit: unnamed, file: Path::Path(stringLiteral: file), line: 6, kind: .expectation, test: "a number parses", named: false),
                    .init(commit: named, file: Path::Path(stringLiteral: file), line: 10, kind: .expectation, test: "a string parses", named: true),
                ]
            )
        }

        @Test func `a removed test is one finding, and none when its declaration went with it`() {
            let old = """
                @Test func `one`() { #expect(one(1) == 1); #expect(one(2) == 2) }
                @Test func `two`() { #expect(two() == "b") }
                """
            let new = """
                @Test func `two`() { #expect(two() == "b") }
                """
            #expect(found(old, new) == ["test one"])
            #expect(found(old, new, source: "func one(_ n: Int) -> Int { n }", "") == [])
            #expect(found(old, new, source: "func one(_ n: Int) -> Int { n }", "func uno(_ n: Int) -> Int { n }") == ["test one"])
        }

        @Test func `an expectation removed beside ones that hold its words is found`() {
            let others = "@Test func `two`() { #expect(a.count == 5); #expect(a.first == 3) }"
            let old = "@Test func `one`() { #expect(a.first == 5); #expect(a.count == 3) }"
            #expect(found(old + "\n" + others, "@Test func `one`() { #expect(a.first == 5) }\n" + others) == ["expectation one"])
            #expect(found(old + "\n" + others, others) == ["test one"])
        }

        @Test func `expectations gathered into arguments are no finding`() {
            let old = "@Test func `one`() { #expect(double(1) == 2); #expect(double(2) == 4) }"
            #expect(found(old, "@Test(arguments: [(1, 2), (2, 4)]) func `one`(n: Int, twice: Int) { #expect(double(n) == twice) }") == [])
        }

        @Test func `an argument kept in a longer one is no finding`() {
            let old = "@Test(arguments: [(\"fo\", \"Zm8=\")]) func `one`(text: String, code: String) { #expect(encode(text) == code) }"
            let new =
                "@Test(arguments: [(\"fo\", \"Zm8=\", \"Zm8\")]) func `one`(text: String, code: String, bare: String) { #expect(encode(text) == code); #expect(encode(text, padded: false) == bare) }"
            #expect(found(old, new) == [])
            #expect(found(new, old) == ["expectation one"])
        }

        @Test func `a removed argument is found, an argument moved to another line is not`() {
            let old = "@Test(arguments: [(1, 2), (2, 4)]) func `doubles`(n: Int, twice: Int) { #expect(double(n) == twice) }"
            #expect(found(old, "@Test(arguments: [(1, 2)]) func `doubles`(n: Int, twice: Int) { #expect(double(n) == twice) }") == ["expectation doubles"])
            #expect(found(old, "@Test(arguments: [\n(2, 4),\n(1, 2),\n]) func `doubles`(n: Int, twice: Int) { #expect(double(n) == twice) }") == [])
        }

        @Test(arguments: [
            ("#expect(a.list == [1, 2])", "#expect(a.list.count == 2)"),
            ("#expect(a.text == \"abc\")", "#expect(a.text.contains(\"abc\"))"),
            ("#expect(a.size == 4)", "#expect(a.size >= 4)"),
            ("#expect(a.size == 4)", "#expect(a.size != 0)"),
            ("#expect(throws: Failure.short) { try a.read() }", "#expect(throws: Failure.self) { try a.read() }"),
            ("#expect(throws: Failure.self) { try a.read() }", "#expect(throws: (any Error).self) { try a.read() }"),
        ])
        func `a loosened expectation is found, a tightened one is not`(tight: String, loose: String) {
            #expect(found(test(tight), test(loose)) == ["loosened one"])
            #expect(found(test(loose), test(tight)) == [])
        }

        @Test(arguments: [
            ("#expect(a.size == 150)", "#expect(a.size == 151)"),
            ("#expect(a.text == \"abc\")", "#expect(a.text == \"abd\")"),
            ("#expect(a.isOpen)", "#expect(!a.isOpen)"),
            ("#expect(a.size == 1)", "#expect(a.size == -1)"),
            ("let all = [Kind.small, .large]\n#expect(a.kind == .small)", "let all = [Kind.small, .large]\n#expect(a.kind == .large)"),
        ])
        func `a changed expected value is found while the tested declaration stands`(old: String, new: String) {
            #expect(found(test(old), test(new)) == ["value one"])
            #expect(found(test(new), test(old)) == ["value one"])
            let names = "var size: Int { 1 }; var text: String { \"\" }; var isOpen: Bool { true }; var kind: Kind { .small }"
            #expect(found(test(old), test(new), source: names, names.replacing("{ 1 }", with: "{ 2 }")) == (old.contains("size") ? [] : ["value one"]))
        }

        @Test(arguments: [
            ("a renamed declaration", "#expect(parse(\"12\").amount == 12)", "#expect(read(\"12\").value == 12)"),
            ("a renamed local", "let n = parse(\"12\")\n#expect(n == 12)", "let number = parse(\"12\")\n#expect(number == 12)"),
            ("an inlined local", "let n = try parse(\"12\")\n#expect(n == 12)", "#expect(try parse(\"12\") == 12)"),
            ("a reformat", "#expect(list(1) == [1, 2])", "#expect(\n    list(1) == [\n        1,\n        2,\n    ]\n)"),
            ("a joined condition", "#expect(a == 1)\n#expect(b == 2)", "#expect(a == 1 && b == 2)"),
            ("swapped sides", "#expect(12 == parse(\"12\"))", "#expect(parse(\"12\") == 12)"),
            ("a required value", "#expect(parse(\"12\") == 12)", "try #require(parse(\"12\") == 12)"),
            ("a member that converts", "#expect(parse(\"a\").type == \"plain\")", "#expect(parse(\"a\").type.description == \"plain\")"),
            ("another call on the same value", "#expect(!done.withLock { $0 })", "#expect(done.load(ordering: .relaxed) == false)"),
            ("two texts joined", "#expect(type(\"pdf\") == Media(\"application\", \"pdf\"))", "#expect(type(\"pdf\") == Media(\"application/pdf\"))"),
            ("another notation", "#expect(parse(\"16\") == 0x10)", "#expect(parse(\"16\") == 16)"),
        ])
        func `a rewrite that expects the same is no finding`(_: String, old: String, new: String) {
            #expect(found(test(old), test(new)) == [])
            #expect(found(test(new), test(old)) == [])
        }

        @Test func `a renamed, moved or split test is no finding`() {
            let old = "@Test func `one`() { #expect(parse(\"1\") == 1); #expect(parse(\"2\") == 2) }"
            #expect(found(old, old.replacing("one", with: "another name")) == [])
            #expect(found(old, "@Test func `a`() { #expect(parse(\"1\") == 1) }\n@Test func `b`() { #expect(parse(\"2\") == 2) }") == [])
            let files = ["Tests/A Tests/A.swift": old, "Tests/B Tests/B.swift": ""]
            let moved = ["Tests/A Tests/A.swift": "", "Tests/B Tests/B.swift": old]
            #expect(found(files, moved) == [])
            #expect(found(files, files.mapValues { _ in "" }) == ["test one"])
        }

        @Test func `a new disabled trait, a new known issue and a wider tolerance are found`() {
            let one = test("#expect(a == 1)")
            #expect(found(one, one.replacing("@Test", with: "@Test(.disabled(\"flaky\"))")) == ["disabled one"])
            #expect(found(one.replacing("@Test", with: "@Test(.disabled(\"flaky\"))"), one) == [])
            #expect(found(one, test("withKnownIssue { #expect(a == 1) }")) == ["known issue one"])
            #expect(found(test("withKnownIssue { #expect(a == 1) }"), one) == [])
            let near = test("#expect(b.isApproximatelyEqual(to: 1, absoluteTolerance: 0.01))")
            #expect(found(near, near.replacing("0.01", with: "0.1")) == ["tolerance one"])
            #expect(found(near.replacing("0.01", with: "0.1"), near) == [])
        }

        @Test func `a removed test that still stands in a file the commit does not touch is no finding`() {
            let one = "@Test func `one`() { let text = \"12\"; #expect(parse(text).amount == 12); #expect(parse(text).rest == \"\") }"
            let copy = "Tests/B Tests/B.swift"
            #expect(found(["Tests/A Tests/A.swift": one, copy: one], ["Tests/A Tests/A.swift": "", copy: one], untouched: [copy]) == [])
            let other = one.replacing("12", with: "13")
            #expect(found(["Tests/A Tests/A.swift": one, copy: other], ["Tests/A Tests/A.swift": "", copy: other], untouched: [copy]) == ["test one"])
        }

        @Test func `a removed overload takes its test along, another overload does not`() {
            let old = "@Test func `one`() { #expect(day(from: 1) == 1) }\n@Test func `two`() { #expect(day(to: 1) == 0) }"
            let new = "@Test func `two`() { #expect(day(to: 1) == 0) }"
            let to = "func day(to n: Int) -> Int { n - 1 }"
            #expect(found(old, new, source: "func day(from n: Int) -> Int { n }\n" + to, to) == [])
            #expect(found(old, new, source: "func day(from n: Int) -> Int { n }\n" + to, "func day(from n: Int) -> Int { n }") == ["test one"])
        }

        @Test func `a removed source file takes along the test file of its name`() {
            let one = "@Test func `one`() { #expect(Set([1]).isOdd) }"
            let old = ["Tests/A Tests/Set.Odd Tests.swift": one, "Sources/A/Set.Odd.swift": "extension Set: Odd {}"]
            #expect(found(old, [:]) == [])
            #expect(found(old, old.merging(["Tests/A Tests/Set.Odd Tests.swift": ""]) { $1 }) == ["test one"])
        }

        @Test func `an expectation another one takes the place of in its test is no finding, one that just goes is`() {
            let old = test("var isDone = false\n#expect(run() == 1)\n#expect(isDone)")
            #expect(found(old, test("let at = clock()\n#expect(run() == 1)\n#expect(at.seconds == 30)")) == [])
            #expect(found(old, test("var isDone = false\n#expect(run() == 1)")) == ["expectation one"])
        }

        @Test func `a test rewritten over the same declarations is no finding, one over others is`() {
            let source = "func parse(_ text: String) -> Int { 1 }\nfunc write(_ n: Int) -> String { \"\" }"
            let old = "@Test func `one`() { #expect(parse(\"12\") == 12) }"
            let new = "@Test(arguments: [(\"7\", 7), (\"-1\", -1)]) func `reads what it wrote`(text: String, n: Int) { let read = parse(text); #expect(read == n); #expect(write(read) == text) }"
            #expect(found(old, new, source: source) == [])
            #expect(found(old, "@Test func `writes`() { #expect(write(7) == \"7\") }", source: source) == ["test one"])
        }

        @Test func `a changed reference is found while the tested declaration stands, a moved one is not`() {
            let tests = "Tests/A Tests/A.swift"
            let reference = "Tests/A Tests/__Snapshots__/A/one.1.txt"
            let moved = "Tests/A Tests/__Snapshots__/A/uno.1.txt"
            let one = test("assertSnapshot(of: page(), as: .lines)")
            #expect(found([tests: one, reference: "old"], [tests: one, reference: "new"]) == ["reference one"])
            #expect(found([tests: one, reference: "old"], [tests: one.replacing("one", with: "uno"), moved: "old"]) == [])
            let source = "Sources/A/A.swift"
            #expect(found([tests: one, reference: "old", source: "func page() { 1 }"], [tests: one, reference: "new", source: "func page() { 2 }"]) == [])
        }

        private func test(_ body: String) -> String { "@Test func `one`() throws {\n\(body)\n}" }

        private func found(_ old: String, _ new: String, source: String = "", _ later: String? = nil) -> [String] {
            found(
                ["Tests/A Tests/A.swift": old, "Sources/A/A.swift": source],
                ["Tests/A Tests/A.swift": new, "Sources/A/A.swift": later ?? source]
            )
        }

        private func found(_ old: [String: String], _ new: [String: String], untouched: Set<String> = []) -> [String] {
            let files = Set(old.keys).union(new.keys).subtracting(untouched).sorted()
            let commit = Git.Commit(
                id: Git.Object.ID(rawValue: String(repeating: "a", count: 40))!,
                message: "Change",
                author: Git.Commit.Author(name: "A Tester", address: "tester@example.com"),
                time: Time.Instant(secondsSinceUnixEpoch: 0)
            )
            let patch = files.map { "diff --git a/\($0) b/\($0)\n" }.joined()
            return Rule.Sweep.Expectations.findings(of: commit, patch: patch, before: { old[$0] }, after: { new[$0] }, standing: { new.keys.sorted() })
                .map { "\($0.kind.rawValue) \($0.test)" }
        }
    }
#endif
