#if Command
    import Rule
    import Testing

    @testable import Rule_Compare

    extension Rule.Compare {
        @Suite struct Test {
            static let source = """
                extension Host.Name {
                    init(lowercasing text: String) {
                        var held = ""
                        for character in text { held.append(character.lowercased()) }
                        self.value = held
                    }

                    var reversedLabels: [String] {
                        let labels = value.split(separator: ".")
                        let reversed = labels.reversed()
                        return reversed.map(String.init)
                    }

                    var short: String {
                        value
                    }

                    func matches(_ other: Host.Name) -> Bool {
                        // a comment is no line of the body
                        value == other.value
                    }
                }
                """

            static func declaration(named name: String) -> Rule.Compare.Declaration? {
                Rule.Compare.Source(source).declarations.first { $0.name == name }
            }

            static func candidate(
                _ name: String,
                _ declaration: String,
                in repository: String = "a",
                kind: String = "method",
                depth: Int = 1
            ) -> Rule.Compare.Candidate {
                .init(repository: .init(owner: "rule-codes", name: repository), module: "A", kind: kind, name: name, declaration: declaration, depth: depth)
            }

            @Test func `functions, initializers and computed properties are read with the length of their bodies`() {
                let read = Rule.Compare.Source(Self.source).declarations
                #expect(read.map(\.name) == ["init", "reversedLabels", "short", "matches"])
                #expect(read.map(\.length) == [3, 3, 1, 1])
                #expect(read.first?.owner == ["Host", "Name"])
                #expect(read.first?.signature == "init(lowercasing:)")
            }

            @Test func `the words asked for come from the name`() {
                #expect(Self.declaration(named: "reversedLabels")?.words == ["reversed", "labels"])
                #expect(Self.declaration(named: "init")?.words == ["name", "lowercasing"])
                #expect(Rule.Compare.Declaration.split("base64URLEncoded") == ["base64", "url", "encoded"])
            }

            @Test func `a used package comes first, then the same result, then the lowest package`() throws {
                let declaration = try #require(Self.declaration(named: "reversedLabels"))
                let found = Rule.Compare.Candidates(
                    declaration: declaration,
                    found: [
                        Self.candidate("B.reversedLabels()", "func reversedLabels() -> Int", in: "low", depth: 1),
                        Self.candidate("C.labelsReversed()", "func labelsReversed() -> [String]", in: "high", depth: 9),
                        Self.candidate("D.reversedLabels()", "func reversedLabels() -> Int", in: "used", depth: 20),
                        Self.candidate("E.reversedLabels()", "func reversedLabels() -> Int", in: "higher", depth: 30),
                        Self.candidate("ReversedLabels", "struct ReversedLabels", in: "used", kind: "struct"),
                    ],
                    using: [.init(owner: "rule-codes", name: "used")]
                )
                #expect(found.ordered.map(\.name) == ["D.reversedLabels()", "C.labelsReversed()", "B.reversedLabels()"])
            }

            @Test func `a part of a word, a test support module and a lone word are no candidate`() throws {
                let declaration = try #require(Self.declaration(named: "matches"))
                let reversed = try #require(Self.declaration(named: "reversedLabels"))
                let support = Rule.Compare.Candidate(
                    repository: .init(owner: "rule-codes", name: "a"),
                    module: "A_Test_Support",
                    kind: "method",
                    name: "A.reversedLabels()",
                    declaration: "func reversedLabels()"
                )
                #expect(Rule.Compare.Candidates(declaration: reversed, found: [support]).ordered == [])
                #expect(!Self.candidate("A.unreversedLabels()", "func unreversedLabels()").names(["reversed", "labels"]))
                let lone = Self.candidate("A.matches()", "func matches()")
                #expect(Rule.Compare.Candidates(declaration: declaration, found: [lone], using: [.init(owner: "rule-codes", name: "a")]).ordered == [])
            }

            @Test func `a candidate the body calls is left out`() throws {
                let declaration = try #require(Self.declaration(named: "reversedLabels"))
                #expect(Self.candidate("Sequence.split(separator:maxSplits:)", "func split()").isCalled(by: declaration))
                #expect(!Self.candidate("A.other(separator:)", "func other()").isCalled(by: declaration))
            }

            @Test func `the packages taken are read from Package resolved`() throws {
                let pins = try Rule.Compare.Pins(
                    json: """
                        {"pins":[{"identity":"a","location":"https://github.com/rule-codes/A.git","state":{"revision":"a69ba08e8cd276f2b8f7c8f0eb879b8e82dcb2ac"}}]}
                        """
                )
                #expect(pins[.init(owner: "rule-codes", name: "a")]?.checkout == "A")
                #expect(pins[.init(owner: "rule-codes", name: "b")] == nil)
            }

            @Test func `census's answer and interface are read`() throws {
                let answer = try Rule.Compare.Answer(
                    json: """
                        {"words":["x"],"matches":[{"repository":"rule-codes/a","module":"A","kind":"method","name":"B.x()",\
                        "declaration":"func x()","depth":3,"head":"abc"}],"left":2}
                        """
                )
                #expect(answer.candidates.map(\.depth) == [3])
                #expect(answer.left == 2)
                let types = Rule.Compare.Answer.types(
                    of: #"{"symbols":[{"kind":"struct","name":"A.B"},{"kind":"method","name":"A.B.c()"}]}"#
                )
                #expect(types == ["A.B"])
            }
        }
    }
#endif
