#if Command
    import Git
    import Rule
    import Testing

    @testable import Rule_CI_Validation

    extension Rule.CI.Validation.Index {
        @Suite
        struct Test {
            static func repository() throws -> Scratch {
                let repository = Scratch()
                #expect(try repository.git(["init", "-q"]) == 0)
                return repository
            }

            @Test func `a folder that is no repository gives Git's own message`() throws {
                let folder = Scratch()
                do throws(Rule.CI.Validation.Defect) {
                    _ = try Rule.CI.Validation.Index.paths(in: folder.root)
                    Issue.record("the folder was read as a repository")
                } catch {
                    #expect(error.message.contains("fatal: not a git repository"))
                }
            }

            @Test func `a force added ignored path is a tracked path`() throws {
                let repository = try Self.repository()
                repository.write("/*\n", to: ".gitignore")
                repository.write("evidence", to: "tracked.txt")
                #expect(try repository.git(["add", "--force", "tracked.txt"]) == 0)
                #expect(try Rule.CI.Validation.Index.paths(in: repository.root) == ["tracked.txt"])
            }

            @Test func `an ambient alternate empty index cannot hide the real index`() throws {
                let repository = try Self.repository()
                repository.write("/*\n", to: ".gitignore")
                repository.write("evidence", to: "tracked.txt")
                #expect(try repository.git(["add", "--force", "tracked.txt"]) == 0)
                #expect(
                    try repository.git(
                        ["read-tree", "--empty"],
                        environment: ["GIT_INDEX_FILE": repository.path("alternate-index")]
                    ) == 0
                )

                #expect(
                    try Rule.CI.Validation.Index.paths(
                        in: repository.root,
                        environment: ["GIT_INDEX_FILE": repository.path("alternate-index")]
                    ) == ["tracked.txt"]
                )
            }
        }
    }
#endif
