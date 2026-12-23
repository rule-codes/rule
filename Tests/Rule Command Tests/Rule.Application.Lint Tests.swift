#if Command
    import Command
    import Git
    import Rule
    import Rule_Source
    import Testing

    import struct Swift.String

    @testable import Rule_Command

    @Test
    func `lint takes no argument, and --fix and --report when given`() throws {
        let plain = try Command.parse(Rule.Application.Lint.self, from: [], initial: .init())
        #expect(!plain.fix)
        #expect(plain.report.isEmpty)

        let fixing = try Command.parse(
            Rule.Application.Lint.self,
            from: ["--fix", "--report", "/tmp/report.json"],
            initial: .init()
        )
        #expect(fixing.fix)
        #expect(fixing.report == "/tmp/report.json")

        #expect(throws: Command.Error.self) {
            _ = try Command.parse(
                Rule.Application.Lint.self,
                from: ["--repository", "rule-codes/geometry"],
                initial: .init()
            )
        }
    }

    @Test
    func `rule codes lint is a verb of the rule command`() throws {
        let command = try Command.parse(
            Rule.Application.CLI.self,
            from: ["lint", "--fix"],
            initial: .lint(.init())
        )
        guard case .lint(let lint) = command else {
            Issue.record("rule codes lint parsed as another verb")
            return
        }
        #expect(lint.fix)
    }

    @Test
    func `lint takes --rules, and --kind with it`() throws {
        let listing = try Command.parse(
            Rule.Application.Lint.self,
            from: ["--rules", "--kind", "test"],
            initial: .init()
        )
        #expect(listing.rules)
        #expect(listing.kind == "test")
        #expect(try Rule.Application.Lint.selection(rules: true, kind: "test", fix: false, report: "") == .test)
        #expect(try Rule.Application.Lint.selection(rules: true, kind: "", fix: false, report: "") == nil)
        #expect(try Rule.Application.Lint.selection(rules: false, kind: "", fix: true, report: "r.json") == nil)
    }

    @Test(arguments: [
        (true, "header", false, ""),
        (false, "test", false, ""),
        (true, "", true, ""),
        (true, "source", false, "report.json"),
    ])
    func `lint refuses a kind that is none, --kind alone, and --rules with --fix or --report`(
        rules: Bool,
        kind: String,
        fix: Bool,
        report: String
    ) {
        #expect(throws: Rule.Error.self) {
            _ = try Rule.Application.Lint.selection(rules: rules, kind: kind, fix: fix, report: report)
        }
    }

    @Test
    func `lint --fix names each repair by file, rule and lines, each file it wrote, made, moved or removed, then each file it left`() {
        let lines = Rule.Application.Lint.lines(
            Rule.Source.Repaired(
                rewritten: ["Sources/A.swift"],
                added: ["Sources/B.swift"],
                deleted: ["Sources/C.swift"],
                moved: [.init(from: "Sources/D.swift", to: "Sources/E.swift")],
                declined: [.init(file: "Sources/F.swift", reason: "no repair")],
                repairs: [
                    .init(rule: "comment in source", file: "Tests/T.swift", lines: [3, 4, 5, 9]),
                    .init(rule: "swift-format", file: "Sources/G.swift", lines: []),
                ]
            )
        )
        #expect(
            lines == [
                "fixed: Tests/T.swift: comment in source: lines 3-5, 9 changed or removed",
                "fixed: Sources/G.swift: swift-format: lines added, none changed",
                "fixed: Sources/A.swift",
                "fixed: Sources/B.swift (new file)",
                "fixed: Sources/D.swift -> Sources/E.swift",
                "fixed: Sources/C.swift (removed, its text is in another file)",
                "not fixed: Sources/F.swift: no repair",
            ]
        )
    }

    @Test
    func `lint takes its class from the inventory row of its repository`() {
        let inventory = Rule.Inventory(rows: [.init(repository: .init(owner: "rule-codes", name: "Byte"), kind: "atom")])
        let (standing, line) = Rule.Application.Lint.standing(of: "rule-codes/byte", in: inventory, stated: "product")
        #expect(standing == .init(kind: "atom", published: true, namespaces: []))
        #expect(line == nil)
    }

    @Test
    func `a repository the inventory does not hold is not public, and --class gives its class`() {
        let (standing, line) = Rule.Application.Lint.standing(of: "coenttb/acme-books", in: .init(rows: []), stated: "product")
        #expect(standing == .init(kind: "product", published: false))
        #expect(line == nil)
    }

    @Test
    func `without --class such a repository lints under the rule bundle, and one line says where its class is`() throws {
        let (standing, line) = Rule.Application.Lint.standing(of: "coenttb/acme-books", in: .init(rows: []), stated: "")
        #expect(standing == .init(kind: "", published: false))
        #expect(Rule.Repository.Coordinate.bundle(kind: standing.kind) == "rule")
        let said = try #require(line)
        #expect(said.contains("not in rule.codes' public inventory"))
        #expect(said.contains("census_placement"))
        #expect(said.contains("--class"))
    }

    @Test
    func `a library census has computed no class for lints under no class, and a line says so`() {
        let inventory = Rule.Inventory(rows: [.init(repository: .init(owner: "rule-codes", name: "letter"))])
        let (standing, line) = Rule.Application.Lint.standing(of: "rule-codes/letter", in: inventory, stated: "")
        #expect(standing.kind.isEmpty)
        #expect(line?.contains("computed no class") == true)
    }

    @Test(arguments: ["atom", "composition", "standard", "extensions", "pre-institute"])
    func `--class takes no class of a library`(stated: Swift.String) {
        #expect(throws: Rule.Error.self) { try Rule.Application.Lint.refuse(library: stated) }
    }

    @Test(arguments: ["", "product", "control", "fork", "host"])
    func `--class takes a class of a repository that is no library`(stated: Swift.String) {
        #expect(throws: Never.self) { try Rule.Application.Lint.refuse(library: stated) }
    }

    @Test
    func `lint takes --inventory and --class`() throws {
        let lint = try Command.parse(
            Rule.Application.Lint.self,
            from: ["--inventory", "/tmp/placement.json", "--class", "product"],
            initial: .init()
        )
        #expect(lint.inventory == "/tmp/placement.json")
        #expect(lint.class == "product")
    }

    @Test(.timeLimit(.minutes(1)))
    func `a ratchet whose baseline cannot be read ends with exit code 2, not 0`() async {
        let ratchet = await Rule.Application.Lint.ratchet { () async throws(Rule.Error) -> (failing: [String], notes: [String]) in
            throw .unmeasured("git could not reach the remote for the parents of 0123456: Connection refused")
        }
        #expect(ratchet.unread)
        #expect(ratchet.failing.isEmpty)
        #expect(ratchet.notes.first?.contains("UNMEASURED") == true)
        #expect(Rule.Application.Lint.code(0, unread: ratchet.unread) == 2)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a ratchet for a repository with no baseline yet goes on as before`() async {
        let note = "ratchet: rule-codes/new has no earlier commit to compare with"
        let ratchet = await Rule.Application.Lint.ratchet { () async throws(Rule.Error) -> (failing: [String], notes: [String]) in
            ([], [note])
        }
        #expect(!ratchet.unread)
        #expect(ratchet.notes == [note])
        #expect(Rule.Application.Lint.code(0, unread: ratchet.unread) == 0)
        #expect(Rule.Application.Lint.code(1, unread: ratchet.unread) == 1)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a ratchet the remote answered without the commit compares nothing and does not fail`() async {
        let ratchet = await Rule.Application.Lint.ratchet { () async throws(Rule.Error) -> (failing: [String], notes: [String]) in
            throw .filesystem("git did not give the parents of 0123456: not our ref")
        }
        #expect(!ratchet.unread)
        #expect(ratchet.notes.first?.hasPrefix("ratchet: nothing was compared") == true)
    }
#endif
