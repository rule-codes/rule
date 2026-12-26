#if Command
    import Git
    import JSON
    import Rule
    import Rule_Composition
    import Rule_Sweep
    import Sweep
    import Testing

    @Suite struct `Rule.Sweep.List Tests` {
        typealias Node = Rule.Composition.Plan.Node

        static func commit(_ digit: Swift.String) -> Swift.String { Swift.String(repeating: digit, count: 40) }

        static func list(base: Swift.String = commit("b"), syntax: Swift.String = commit("5")) throws -> Rule.Sweep.List {
            try .init(
                json: """
                    [{"name":"unrelated","sha":"\(commit("d"))","role":"row"},
                     {"name":"swiftlang/swift-syntax","sha":"\(syntax)","role":"package","version":"604.0.0"},
                     {"name":"app","sha":"\(commit("a"))","role":"row","version":"0.1.0"},
                     {"name":"rule-forks/base","sha":"\(base)","role":"outside"}]
                    """
            )
        }

        static func graph(base: Swift.String = "b") -> [Swift.String: Node] {
            [
                "app": .init(name: "app", kind: nil, files: 1, dependencies: ["base"], content: "a", outside: ["swiftlang/swift-syntax"]),
                "base": .init(name: "base", kind: nil, files: 1, dependencies: [], content: base),
                "unrelated": .init(name: "unrelated", kind: nil, files: 1, dependencies: [], content: "d"),
            ]
        }

        static func key(of name: Swift.String, base: Swift.String = "b", on list: Rule.Sweep.List) throws -> Swift.String {
            let subject = try #require(Rule.Sweep.Subject(name, in: graph(base: base)))
            return list.key(of: subject, compiler: "swift 6.4.4", machine: "image", check: "validate:1")
        }

        @Test func `one list has one digest, whatever the order it was written in, and another commit gives another`() throws {
            let list = try Self.list()
            #expect(try Rule.Sweep.List(json: list.text) == list)
            #expect(try Rule.Sweep.List(list.entries.reversed()).digest == list.digest)
            #expect(try Rule.Sweep.List.file(list.digest) == "lists/\(list.digest).json")
            let sha = try #require(Git.Object.ID(rawValue: Self.commit("c")))
            #expect(try list.replacing("rule-forks/base", with: sha) == Self.list(base: Self.commit("c")))
            #expect(try list.replacing("rule-forks/base", with: sha).digest != list.digest)
            #expect(throws: Rule.Error.self) { try list.replacing("absent", with: sha) }
        }

        @Test func `a list says which repositories are tested, whose they are and which versions it holds`() throws {
            let list = try Self.list()
            #expect(list.rows == ["app", "unrelated"])
            #expect(list.repositories.map { "\($0.owner)/\($0.repository)" } == ["rule-codes/app", "rule-forks/base", "rule-codes/unrelated"])
            #expect(list.versions == ["swiftlang/swift-syntax": Self.commit("5")])
            let pin = try JSON.parse(list.resolved)["pins"][0]
            #expect(Swift.String(pin["identity"]) == "swift-syntax")
            #expect(Swift.String(pin["state"]["version"]) == "604.0.0")
        }

        @Test(arguments: [
            "[]", "{", #"[{"name":"app","sha":"main","role":"row"}]"#, #"[{"name":"app","sha":"\#(commit("a"))","role":"else"}]"#,
            #"[{"name":"app","sha":"\#(commit("a"))","role":"row","version":"main"}]"#, #"[{"name":"o/x","sha":"\#(commit("a"))","role":"package"}]"#,
            #"[{"name":"app","sha":"\#(commit("a"))","role":"row"},{"name":"rule-forks/app","sha":"\#(commit("b"))","role":"row"}]"#,
            #"[{"name":"a/../b","sha":"\#(commit("a"))","role":"row"}]"#,
        ])
        func `a list that names no commit, no role, or one name twice is refused`(text: Swift.String) {
            #expect(throws: Rule.Error.self) { try Rule.Sweep.List(json: text) }
        }

        @Test func `a digest that is none is no file's name`() {
            for text in ["", "main", "../state/linux", Swift.String(repeating: "A", count: 64)] {
                #expect(throws: Rule.Error.self) { try Rule.Sweep.List.file(text) }
            }
        }

        @Test func `another commit of one package changes its key and the key of what stands on it, and no other`() throws {
            let list = try Self.list()
            let next = try Self.list(base: Self.commit("c"))
            #expect(try Self.key(of: "base", on: list) != Self.key(of: "base", base: "c", on: next))
            #expect(try Self.key(of: "app", on: list) != Self.key(of: "app", base: "c", on: next))
            #expect(try Self.key(of: "unrelated", on: list) == Self.key(of: "unrelated", base: "c", on: next))
        }

        @Test func `another version from outside changes only the key of what may take it`() throws {
            let list = try Self.list()
            let next = try Self.list(syntax: Self.commit("6"))
            #expect(try Self.key(of: "app", on: list) != Self.key(of: "app", on: next))
            #expect(try Self.key(of: "base", on: list) == Self.key(of: "base", on: next))
        }

        @Test func `a line measured at another commit or version than the list's is notrun with the reason`() throws {
            let list = try Self.list()
            func held(sha: Swift.String = Self.commit("a"), outside: Swift.String) throws -> JSON {
                list.held(try JSON.parse(#"{"name":"app","sha":"\#(sha)","state":"green","detail":"fine","measurement":{"outside":"\#(outside)"}}"#))
            }
            #expect(Swift.String(try held(outside: "swiftlang/swift-syntax@\(Self.commit("5"))")["state"]) == "green")
            #expect(Swift.String(try held(outside: "swiftlang/swift-syntax@unresolved")["state"]) == "green")
            #expect(
                Swift.String(try held(outside: "swiftlang/swift-syntax@\(Self.commit("6"))")["detail"])
                    == "not measured on the list: swiftlang/swift-syntax resolved to 6666666, not to the list's 5555555"
            )
            #expect(Swift.String(try held(outside: "apple/swift-nio@\(Self.commit("5"))")["state"]) == "notrun")
            #expect(Swift.String(try held(sha: Self.commit("c"), outside: "")["state"]) == "notrun")
        }

        @Test func `a kept line comes back at the asked commit with its run, and only the newest few of a repository stay`() throws {
            let line = try JSON.parse(#"{"name":"app","sha":"\#(Self.commit("a"))","state":"green","detail":"fine","key":"old"}"#)
            var kept = Rule.Sweep.List.Kept()
            let app = Rule.Repository.Slug(owner: "rule-codes", name: "app")
            for number in 0..<9 {
                kept.keep([.init(key: "\(number)", repository: app, origin: .init(run: "run/\(number)", at: "then"), line: line)])
            }
            #expect(kept.line("0", of: app) == nil)
            #expect(kept.line("8", of: .init(owner: "rule-codes", name: "other")) == nil)
            let lines = try kept.text.split(separator: "\n").map { try JSON.parse(Swift.String($0)) }
            let found = try #require(try Rule.Sweep.List.Kept(lines: lines).line("8", of: app))
            let reused = found.reused(at: try #require(Git.Object.ID(rawValue: Self.commit("c"))), count: "new")
            #expect(Swift.String(reused["sha"]) == Self.commit("c"))
            #expect(Swift.String(reused["key"]) == "new")
            #expect(Swift.String(reused["detail"]) == "fine (reused from run/8 of then: nothing it was measured on has changed)")
        }
    }
#endif
