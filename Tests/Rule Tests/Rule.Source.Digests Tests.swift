#if Command
    import File_System
    import Git
    import Rule
    import Rule_Source
    import Source_Profile
    import Testing

    private func digest(_ hex: Character) -> Rule.Source.Profile.Digest { .init(Swift.String(repeating: hex, count: 64)) }

    @Test
    func `a file that has not changed is not hashed again`() throws {
        let root = Fixture.temporaryPath(Fixture.uniqueName())
        try Fixture.createDirectory(root)
        defer { try? Fixture.remove(root) }
        let path = Fixture.join(root, "tool")
        let file = try File.Path(path)
        try Fixture.write(bytes: Swift.Array("one".utf8), to: path)

        let digests = Rule.Source.Digests()
        var hashed = 0
        let first = digests.digest(of: file) { () -> Rule.Source.Profile.Digest in
            hashed += 1
            return digest("a")
        }
        let second = digests.digest(of: file) { () -> Rule.Source.Profile.Digest in
            hashed += 1
            return digest("b")
        }
        #expect(first == digest("a"))
        #expect(second == digest("a"))
        #expect(hashed == 1)
    }

    @Test
    func `a file that changed is hashed again`() throws {
        let root = Fixture.temporaryPath(Fixture.uniqueName())
        try Fixture.createDirectory(root)
        defer { try? Fixture.remove(root) }
        let path = Fixture.join(root, "tool")
        let file = try File.Path(path)
        try Fixture.write(bytes: Swift.Array("one".utf8), to: path)

        let digests = Rule.Source.Digests()
        _ = digests.digest(of: file) { () -> Rule.Source.Profile.Digest in digest("a") }
        try Fixture.write(bytes: Swift.Array("two".utf8), to: path)
        let again = digests.digest(of: file) { () -> Rule.Source.Profile.Digest in digest("b") }
        #expect(again == digest("b"))
    }

    @Test
    func `the digests a run keeps in a tools directory serve the next run`() throws {
        let root = Fixture.temporaryPath(Fixture.uniqueName())
        try Fixture.createDirectory(root)
        defer { try? Fixture.remove(root) }
        let path = Fixture.join(root, "tool")
        let file = try File.Path(path)
        try Fixture.write(bytes: Swift.Array("one".utf8), to: path)
        let tools = File.Directory(try File.Path(root))

        let earlier = Rule.Source.Digests()
        earlier.keep(in: tools)
        _ = earlier.digest(of: file) { () -> Rule.Source.Profile.Digest in digest("a") }

        let later = Rule.Source.Digests()
        later.keep(in: tools)
        var hashed = false
        let kept = later.digest(of: file) { () -> Rule.Source.Profile.Digest in
            hashed = true
            return digest("b")
        }
        #expect(kept == digest("a"))
        #expect(!hashed)
    }

    @Test
    func `a file that cannot be inspected is always hashed`() {
        let digests = Rule.Source.Digests()
        var hashed = 0
        for _ in 0..<2 {
            _ = digests.digest(of: "/nonexistent/rule-digests-test") { () -> Rule.Source.Profile.Digest in
                hashed += 1
                return digest("a")
            }
        }
        #expect(hashed == 2)
    }
#endif
