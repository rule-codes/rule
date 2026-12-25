#if Command
    import Rule
    import Rule_Fork
    import Testing

    @testable import Rule_Command

    @Suite struct `Rule.Application.Fork Tests` {
        typealias Fork = Rule.Application.Fork
        typealias Issue = Rule.Application.Lint.Growth.Issue

        static let packages = Rule.Inventory(rows: [
            .init(repository: .init(owner: "rule-codes", name: "box"), kind: "composition"),
            .init(repository: .init(owner: "rule-codes", name: "old"), archived: true),
            .init(repository: .init(owner: "rule-codes", name: "Issues"), kind: "control"),
            .init(repository: .init(owner: "rule-forks", name: "a-b"), kind: "fork"),
        ])

        static func standing(_ text: Swift.String) async -> [Rule.Fork.Fallback.Standing] {
            let accepted = Rule.Fork.Accepted(readme: "## What differs from it\n\n- fallback `Box.parse`: a text in UTF-16, \(text)\n")
            let states: [Swift.String: Issue.State] = ["7": .open, "8": .closed]
            return await Fork.fallbacks(of: accepted, packages: Self.packages) { states[$0.number] ?? .unread }.map(\.standing)
        }

        @Test func `the default traits of a manifest that computes them are read from its dump`() {
            let dump = """
                {"name": "original", "traits": [
                  {"name": "Shrinking", "enabledTraits": []},
                  {"name": "default", "enabledTraits": ["Shrinking"]}
                ]}
                """
            #expect(Rule.Application.Fork.defaults(dumped: dump) == ["Shrinking"])
            #expect(Rule.Application.Fork.defaults(dumped: #"{"name": "original", "traits": [{"name": "Shrinking", "enabledTraits": []}]}"#) == nil)
            #expect(Rule.Application.Fork.defaults(dumped: "error: no manifest") == nil)
        }

        @Test func `a fallback names an open issue of a package by its short form, its address or a link`() async {
            for text in [
                "rule-codes/box#7.", "https://github.com/rule-codes/box/issues/7", "[rule-codes/box#7](https://github.com/rule-codes/box/issues/7)",
                "rule-codes/box#8, now rule-codes/box#7",
            ] {
                #expect(await Self.standing(text) == [.open("rule-codes/box#7")])
            }
        }

        @Test func `a closed issue, one outside the packages of rule.codes and no issue are told apart, and an unread one is said to be so`() async {
            #expect(await Self.standing("rule-codes/box#8") == [.closed("rule-codes/box#8")])
            #expect(await Self.standing("https://github.com/rule-codes/box/issues/8") == [.closed("rule-codes/box#8")])
            #expect(await Self.standing("rule-codes/box#9") == [.unread("rule-codes/box#9")])
            for repository in ["rule-codes/Issues", "rule-codes/old", "rule-forks/a-b", "outside/box"] {
                #expect(await Self.standing("\(repository)#7") == [.foreign("\(repository)#7")])
            }
            #expect(await Self.standing("there is no issue yet") == [.unnamed])
        }

        @Test func `an issue's state is read from GitHub's answer, one that is not there is not open, and no answer is unread`() {
            #expect(Fork.state(answer: #"{"number":7,"state":"open"}"#, said: "") == .open)
            #expect(Fork.state(answer: #"{"number":7,"state":"closed"}"#, said: "") == .closed)
            #expect(Fork.state(answer: "no json", said: "") == .unread)
            #expect(Fork.state(answer: nil, said: "curl: (22) The requested URL returned error: 404") == .closed)
            #expect(Fork.state(answer: nil, said: "curl: (22) The requested URL returned error: 403") == .unread)
        }
    }
#endif
