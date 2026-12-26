#if Command
    import Git
    import JSON
    import Rule
    import Testing

    @testable import Rule_Fork

    @Suite struct `Rule.Fork.Input Tests` {
        typealias Input = Rule.Fork.Input
        typealias Answers = Rule.Fork.Input.Answers

        static func answers(_ lines: [Swift.String]) -> Answers {
            var answers = Answers()
            _ = answers.take(lines.joined(separator: "\n"))
            return answers
        }

        @Test func `the answers of a run are read by input, and a run that ended says so`() {
            var answers = Answers()
            let ended = answers.take("0\tinput\ta: 1\t\n0\tgives\tab\t\n0\trefuses\tcd | ef\t12\n1\tgives\tab\t\nend\n")
            #expect(ended)
            #expect(answers.inputs == [0: "a: 1"])
            #expect(answers.cases[0] == [.init(kind: .gives, text: "ab"), .init(kind: .refuses, text: "cd | ef", message: "12")])
            let stopped = !answers.take("2\tgives\tab\t\n")
            #expect(stopped)
            #expect(answers.cases[2]?.count == 1)
        }

        @Test func `an operation that ends its process is an answer, and the run goes on after it`() {
            var answers = Self.answers(["4\tgives\tab\t"])
            let next = answers.end(at: answers.place(after: 4, of: 3), of: 3, "132")
            #expect(answers.cases[4]?.last == .init(kind: .ends, message: "132"))
            #expect(next == (4, 2))
            let last = answers.end(at: next, of: 3, "132")
            #expect(last == (5, 0))
        }

        @Test func `the progress of a run counts the inputs answered and the ends of the process by exit code`() {
            var answers = Self.answers(["0\tgives\tab\t", "1\tgives\tab\t"])
            #expect(answers.progress(of: 9) == "2 of 9 inputs answered, no end of the process")
            for (number, code) in [(2, "142"), (3, "134"), (4, "142")] { _ = answers.end(at: (number, 0), of: 1, code) }
            #expect(answers.progress(of: 9) == "5 of 9 inputs answered, ends of the process: 1 with exit code 134, 2 with exit code 142")
        }

        @Test func `the kept texts stand for the hashes, and an end of the process stays`() {
            var answers = Self.answers(["4\tgives\ta1\t"])
            _ = answers.end(at: (4, 1), of: 3, "133")
            _ = answers.take("4\tgives\tc3\t")
            let kept = Self.answers(["4\tgives\tone\t", "4\tgives\tthree\t"])
            #expect(answers.whole(4, from: kept).map(\.said) == ["gives one", "ends 133", "gives three"])
        }

        @Test func `two answers are shown from shortly before their first difference`() {
            let lead = Swift.String(repeating: "a", count: 100)
            let shown = Input.Answer.differing(lead + "b", lead + "c")
            #expect(shown.0 == "…" + Swift.String(repeating: "a", count: 60) + "b")
            #expect(shown.1.hasSuffix("ac"))
        }

        @Test func `two sides that refuse with other words differ by another message only`() {
            let theirs = Self.answers(["0\trefuses\tab\t1", "1\trefuses\tab\t1", "2\tgives\tab\t", "3\tgives\tab\t"])
            let ours = Self.answers(["0\trefuses\tab\t2", "1\trefuses\tcd\t1", "2\trefuses\t\t1", "3\tgives\tab\t"])
            #expect(theirs.differing(from: ours) == [0, 1, 2])
            #expect(theirs.refused(beside: ours, on: 0) == [Input.message])
            #expect(theirs.refused(beside: ours, on: 1) == nil)
            #expect(theirs.refused(beside: ours, on: 2) == nil)
            #expect(theirs.refused(beside: ours, on: 3) == [])
        }

        @Test func `a result more or fewer before a refusal is that cause at the last, and another result is not`() {
            let theirs = Self.answers(["0\trefuses\tab | cd\t1", "1\trefuses\t\t1", "2\trefuses\tab | cd\t1"])
            let ours = Self.answers(["0\trefuses\tab\t2", "1\trefuses\tab\t1", "2\trefuses\tab | ce\t1"])
            for number in 0...2 { #expect(theirs.refused(beside: ours, on: number) == nil) }
            #expect(theirs.refused(beside: ours, on: 0, isLast: true) == [Input.before])
            #expect(theirs.refused(beside: ours, on: 1, isLast: true) == [Input.before])
            #expect(theirs.refused(beside: ours, on: 2, isLast: true) == nil)
        }

        @Test func `the README accepts a cause by its name, never an input without one`() {
            let readme = "## What differs from Box\n\n- input `an empty value`: the standard allows it.\n- input `input 7`: no cause.\n- input `a tab`: gone.\n"
            let known = Input.Gap(cause: "an empty value", numbers: [1, 2], message: "")
            let unlisted = Input.Gap(cause: "a colon", numbers: [3], message: "")
            let unexplained = Input.Gap(cause: "", numbers: [7], message: "")
            let review = Rule.Fork.Accepted(readme: readme).review([known, unlisted, unexplained])
            #expect(review.accepted == [known])
            #expect(review.unlisted == [unlisted, unexplained])
            #expect(review.stale.map(\.subject) == ["input 7", "a tab"])
            let subject = Rule.Fork.Oracle.Subject(
                repository: .init(owner: "rule-forks", name: "a-Box"),
                revision: Git.Object.ID(rawValue: "1000000000000000000000000000000000000000")!,
                upstream: "https://github.com/a/Box",
                matches: "1.0.0"
            )
            let line = unexplained.json(of: subject, listed: false)
            #expect(Swift.String(line["kind"]) == "input")
            #expect(Swift.String(line["symbol"]) == "input 7")
        }

        @Test func `the program's manifest names the package by its folder and takes each library`() {
            let manifest = Input.Program.manifest(of: "/work/a \"b\"/Box", named: "Box", products: ["Box", "Box Lid"])
            #expect(manifest.contains(#".package(path: "/work/a \"b\"/Box")"#))
            #expect(manifest.contains(#"dependencies: [.product(name: "Box", package: "Box"), .product(name: "Box Lid", package: "Box")]"#))
            #expect(Input.Program.names("cause", in: "operation\tread\ncause\ta tab\n") == ["a tab"])
        }

        @Test func `the program's manifest asks for the package's default traits by name`() {
            let manifest = Input.Program.manifest(of: "/work/Box", named: "Box", products: ["Box"], traits: ["Lid"])
            #expect(manifest.hasPrefix("// swift-tools-version: 6.1\n"))
            #expect(manifest.contains(#".package(path: "/work/Box", traits: ["Lid"])"#))
            #expect(manifest.contains("swiftLanguageModes: [.v5]"))
        }

        @Test func `the stated traits are one name on each line, and an empty list asks for none`() {
            #expect(Input.traits(stated: "Lid\n\n  default \r\nHinge\n") == ["Lid", "default", "Hinge"])
            #expect(Input.traits(stated: "\n").isEmpty)
            let manifest = Input.Program.manifest(of: "/work/Box", named: "Box", products: ["Box"], traits: [])
            #expect(manifest.contains(#".package(path: "/work/Box", traits: [])"#))
        }
    }
#endif
