#if Command
    import Rule
    import Rule_Index
    import Testing

    @Suite struct `Rule.Index.Record Tests` {
        @Test func `a file that is no index, is compressed or ends early is refused`() {
            #expect(throws: Rule.Index.Error.signature) { try Rule.Index.Record(parsing: Swift.Array("text".utf8)) }
            #expect(throws: Rule.Index.Error.signature) { try Rule.Index.Record(parsing: Swift.Array("IDXU".utf8)) }
            #expect(throws: Rule.Index.Error.compressed) { try Rule.Index.Record(parsing: Swift.Array("CIDXR".utf8)) }
            #expect(throws: Rule.Index.Error.malformed) { try Rule.Index.Record(parsing: Swift.Array("IDXR".utf8) + [0x01, 0x02, 0x03]) }
        }

        @Test func `an index of another format version is refused`() {
            let bytes: [Swift.UInt8] = Swift.Array("IDXR".utf8) + [0x21, 0x0c, 0, 0, 1, 0, 0, 0, 0x03, 0x02, 0x03, 0]
            #expect(throws: Rule.Index.Error.version(6)) { try Rule.Index.Record(parsing: bytes) }
        }

        @Test func `a record is found under the last two characters of its name`() {
            #expect(Rule.Index.path(record: "Kit.swift-3AB9") == "records/B9/Kit.swift-3AB9")
        }
    }
#endif
