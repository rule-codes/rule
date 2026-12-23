#if Command
    import Git
    import Rule
    import Rule_Repository_Policy
    import Testing

    extension Rule.Repository.Policy.Name {
        @Suite
        struct Test {
            static func messages(_ paths: Swift.String...) -> [Swift.String] {
                Rule.Repository.Policy.Name.messages(in: paths.compactMap(Git.Path.init(rawValue:)))
            }

            @Test
            func `two files that differ only in case are one finding that names both`() {
                #expect(
                    Self.messages("Sources/XML/XML.parse.swift", "Sources/XML/XML.Parse.swift", "Sources/XML/XML.swift") == [
                        "`Sources/XML/XML.Parse.swift` and `Sources/XML/XML.parse.swift` are one name on macOS and Windows, which ignore case "
                            + "and how an accent is encoded, so Git keeps one of the two there. Mend the design, so that the two things they hold become "
                            + "one or read differently."
                    ]
                )
            }

            @Test
            func `two folders that differ only in case are one finding, whatever they hold`() {
                let messages = Self.messages("Sources/Kit/A.swift", "Sources/Kit/B.swift", "Sources/kit/A.swift", "Sources/kit/C.swift")
                #expect(messages.count == 1)
                #expect(messages.first?.hasPrefix("`Sources/Kit` and `Sources/kit` are one name") == true)
            }

            @Test
            func `two names that differ only in how an accent is encoded clash`() {
                #expect(Self.messages("Tests/caf\u{E9}.txt", "Tests/cafe\u{301}.txt").count == 1)
                #expect(Self.messages("Tests/caf\u{E9}.txt", "Tests/cafe.txt").isEmpty)
            }

            @Test(arguments: [
                ("Resources/a:b.png", "a-b.png"), ("Resources/aux.json", "file-aux.json"), ("Resources/end. ", "end"), ("notes./a.md", "notes"),
            ])
            func `a tracked file of any kind with a name Windows refuses is a finding`(_ path: Swift.String, _ suggested: Swift.String) {
                let messages = Self.messages(path)
                #expect(messages.count == 1)
                #expect(messages.first?.hasSuffix("Rename it, such as `\(suggested)`.") == true)
            }

            @Test
            func `names that look close are allowed`() {
                #expect(
                    Self.messages(
                        "Sources/XML/XML.Parse.swift",
                        "Sources/XML/XML.Parser.swift",
                        "Sources/Kit/A.swift",
                        "Tests/Kit/A.swift",
                        "Resources/auxiliary.json",
                        "Resources/com10.txt",
                        ".gitignore"
                    ).isEmpty
                )
            }

            @Test
            func `a path over 200 characters is a finding`() {
                let folder = Swift.String(repeating: "a", count: 195)
                #expect(Self.messages("\(folder)/b.md").isEmpty)
                #expect(Self.messages("\(folder)/bcd.md").count == 1)
            }
        }
    }
#endif
