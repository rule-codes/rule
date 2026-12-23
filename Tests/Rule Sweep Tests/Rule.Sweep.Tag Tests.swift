#if Command
    import Git
    import Rule
    import Rule_Sweep
    import Testing

    @Suite struct `Rule.Sweep.Tag Tests` {
        static let a = Git.Object.ID(rawValue: Swift.String(repeating: "a", count: 40))!
        static let b = Git.Object.ID(rawValue: Swift.String(repeating: "b", count: 40))!
        static let c = Git.Object.ID(rawValue: Swift.String(repeating: "c", count: 40))!

        @Test func `the latest tag is the highest version, not the last line, and a tag object gives its commit`() {
            let listing = """
                \(Self.a)\trefs/tags/0.10.0
                \(Self.b)\trefs/tags/0.10.0^{}
                \(Self.c)\trefs/tags/0.9.0
                """
            #expect(Rule.Sweep.Tag.latest(in: listing) == .init(name: "0.10.0", head: Self.b))
        }

        @Test func `a tag that is no version, and a version before its release, is no baseline`() {
            let listing = """
                \(Self.a)\trefs/tags/build
                \(Self.b)\trefs/tags/1.0.0-beta.1
                \(Self.c)\trefs/tags/0.1.0
                """
            #expect(Rule.Sweep.Tag.latest(in: listing) == .init(name: "0.1.0", head: Self.c))
            #expect(Rule.Sweep.Tag.latest(in: "\(Self.a)\trefs/tags/build") == nil)
            #expect(Rule.Sweep.Tag.latest(in: "") == nil)
        }

        @Test func `the tags census holds are read from its readiness by repository, and an answer without them holds none`() {
            let ready = #"[{"repository": "Stack/Box", "tag": {"name": "0.1.0", "head": "\#(Self.a)"}}, {"repository": "stack/bare", "tag": null}, {"repository": "stack/old"}]"#
            #expect(Rule.Sweep.Tag.held(in: ready) == ["stack/box": .init(name: "0.1.0", head: Self.a)])
            #expect(Rule.Sweep.Tag.held(in: "no answer") == [:])
        }
    }
#endif
