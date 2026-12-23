#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Reader {
        @Suite struct Test {
            static let versions = ["d": 21, "c": 21, "b": 20, "a": 20]

            @Test
            func `the version is read from the reader's source and from the server's answer`() {
                #expect(Rule.Application.Sweep.Reader.version(in: "extension A {\n    public static let version: Version = 21\n}") == 21)
                #expect(Rule.Application.Sweep.Reader.version(in: "enum A {}") == nil)
                #expect(Rule.Application.Sweep.Reader.stored(in: "{\"reader\":20,\"owners\":[]}") == 20)
                #expect(Rule.Application.Sweep.Reader.stored(in: "<html>") == nil)
            }

            @Test(arguments: [(20, "b"), (21, "d"), (19, "d"), (nil, "d")] as [(Swift.Int?, Swift.String)])
            func `the newest commit of the stored version is chosen, else the head`(stored: Swift.Int?, commit: Swift.String) async throws {
                let chosen = try await Rule.Application.Sweep.Reader.chosen(of: ["d", "c", "b", "a"], stored: stored) { Self.versions[$0] }
                #expect(chosen == commit)
            }

            @Test
            func `a repository without commits gives none`() async throws {
                #expect(try await Rule.Application.Sweep.Reader.chosen(of: [], stored: 20) { _ in nil } == nil)
            }
        }
    }
#endif
