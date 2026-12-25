#if Command
    import Command
    import DWARF
    import Object_Code
    import Rule
    import Testing

    @testable import Rule_Command

    @Suite struct `Rule.Application.Secrets Tests` {
        static func finding(_ kind: `Object Code`.Secret.Finding.Kind, line: Swift.UInt64) -> `Object Code`.Secret.Finding {
            .init(kind: kind, function: "inner", address: line, line: .init(file: "/work/kit/Sources/Kit/Kit.swift", line: line, column: 1))
        }

        static let leaking = `Object Code`.Secret.Verdict(
            function: "sign",
            object: "kit.o",
            marks: [nil],
            findings: [finding(.branch, line: 7), finding(.unknown(.call("given")), line: 9), finding(.trap, line: 3), finding(.release, line: 12)],
            escapes: true
        )

        static let clean = `Object Code`.Secret.Verdict(function: "seal", object: "kit.o", marks: [nil], findings: [], escapes: false)

        @Test func `each step is named with its kind, line and function, and a release is shown`() {
            let lines = Rule.Application.Secrets.lines("kit", [Self.leaking, Self.clean], names: ["sign": "Kit.sign()"], json: false)
            #expect(
                lines == [
                    "kit: 2 functions take a secret; 1 steps depend on it (branch 1, address 0, time 0); 1 unknown; 1 traps; 1 releases; 1 clean",
                    "Kit.sign() [its result may hold a secret, and its callers are not checked]",
                    "    branch Sources/Kit/Kit.swift:7 in inner",
                    "    release Sources/Kit/Kit.swift:12 in inner",
                    "    trap Sources/Kit/Kit.swift:3 in inner",
                    "    unknown Sources/Kit/Kit.swift:9 in inner: a call outside the build is given a secret: given",
                    "seal",
                ]
            )
        }

        @Test func `--json gives the counts first and then each finding`() {
            let lines = Rule.Application.Secrets.lines("kit", [Self.leaking], names: [:], json: true)
            #expect(lines.count == 5)
            #expect(lines.first?.contains(#""marked":1"#) == true)
            #expect(lines.first?.contains(#""leaks":1"#) == true)
            #expect(lines.last?.contains(#""kind":"unknown""#) == true)
        }

        @Test func `a package without a mark has a line of zeroes`() {
            #expect(Rule.Application.Secrets.lines("kit", [], names: [:], json: false).count == 1)
        }

        @Test func `secrets takes --build, --all and --json`() throws {
            let command = try Command.parse(Rule.Application.Secrets.self, from: ["--build", "out", "--all", "--json"], initial: .init())
            #expect(command.build == "out")
            #expect(command.all)
            #expect(command.json)
        }

        @Test func `the help says what the check does not see`() {
            let help = Rule.Application.Secrets.configuration.discussion
            for word in ["speculative execution", "power", "a compiler of another version"] { #expect(help.contains(word)) }
        }
    }
#endif
