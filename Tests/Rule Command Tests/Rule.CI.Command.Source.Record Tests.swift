#if Command
    import File_System
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.CI.Command.Source.Record {
        @Suite struct Test {
            typealias Record = Rule.CI.Command.Source.Record

            static let repository = Rule.Repository.Slug(owner: "rule-codes", name: "example")
            static let revision = "0123456789abcdef0123456789abcdef01234567"
            static let measurer = Swift.String(repeating: "a", count: 64)

            static func temporary() throws -> File.Directory {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-record-tests", key: "", suffix: "")
                return File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-record-tests-"))
            }

            @Test func `the text of counts reads back as the same counts`() {
                let counts = ["comment in source": 2, "raw value access": 0, "forwarder": 17]
                #expect(Record.parse(Record.text(counts)) == counts)
                #expect(Record.parse(Record.text([:])) == [:])
            }

            @Test func `a text that is not a whole record is no counts`() {
                #expect(Record.parse("") == nil)
                #expect(Record.parse("counts\nforwarder\t2") == nil)
                #expect(Record.parse("counts\nforwarder\t-1\n") == nil)
                #expect(Record.parse("counts\nforwarder\ttwo\n") == nil)
                #expect(Record.parse("counts\nforwarder\t1\nforwarder\t2\n") == nil)
                #expect(Record.parse("forwarder\t1\n") == nil)
            }

            @Test func `kept counts are read back for the same commit and measurer only`() throws {
                let tools = try Self.temporary()
                defer { try? tools.delete.recursive() }
                let counts = ["forwarder": 3]
                #expect(Record.counts(of: Self.repository, at: Self.revision, measurer: Self.measurer, in: tools) == nil)
                Record.keep(counts, of: Self.repository, at: Self.revision, measurer: Self.measurer, in: tools)
                #expect(Record.counts(of: Self.repository, at: Self.revision, measurer: Self.measurer, in: tools) == counts)
                let other = Swift.String(repeating: "b", count: 64)
                #expect(Record.counts(of: Self.repository, at: Self.revision, measurer: other, in: tools) == nil)
                let parent = "1123456789abcdef0123456789abcdef01234567"
                #expect(Record.counts(of: Self.repository, at: parent, measurer: Self.measurer, in: tools) == nil)
                let sibling = Rule.Repository.Slug(owner: "rule-codes", name: "other")
                #expect(Record.counts(of: sibling, at: Self.revision, measurer: Self.measurer, in: tools) == nil)
            }

            @Test func `without a tools directory nothing is kept`() {
                Record.keep(["forwarder": 1], of: Self.repository, at: Self.revision, measurer: Self.measurer, in: nil)
                #expect(Record.counts(of: Self.repository, at: Self.revision, measurer: Self.measurer, in: nil) == nil)
            }
        }
    }
#endif
