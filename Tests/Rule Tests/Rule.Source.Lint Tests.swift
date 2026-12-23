#if Command
    import File_System
    import Git
    import Rule
    import Rule_Source
    import Rule_Source_Workspace
    import Testing

    import struct Swift.String

    @Test(arguments: [
        ("https://github.com/rule-codes/geometry", "rule-codes/geometry"),
        ("https://github.com/rule-codes/geometry.git", "rule-codes/geometry"),
        ("https://github.com/rule-codes/geometry/", "rule-codes/geometry"),
        ("git@github.com:rule-codes/geometry.git", "rule-codes/geometry"),
        ("ssh://git@github.com/rule-codes/geometry.git", "rule-codes/geometry"),
        ("http://local_proxy@127.0.0.1:40783/git/rule-codes/geometry", "rule-codes/geometry"),
        ("/srv/mirrors/rule-codes/geometry", "rule-codes/geometry"),
    ])
    func `the repository is the last two segments of origin's URL`(remote: String, expected: String) {
        #expect(Rule.Source.Workspace.repository(remote: remote)?.description == expected)
    }

    @Test(arguments: ["", "swift-geometry", "https://github.com/swift-geometry", "https://github.com", "git@github.com:"])
    func `a URL that names no owner and name gives no repository`(remote: String) {
        #expect(Rule.Source.Workspace.repository(remote: remote) == nil)
    }

    @Test
    func `the pinned tools are kept once per account, under the cache directory`() throws {
        typealias Lint = Rule.Source.Application
        let cache = Fixture.temporaryPath("cache")
        let home = Fixture.temporaryPath("home")
        let underCache = try File.Directory(validating: Fixture.join(cache, "rule/source-tools"))
        let underHome = try File.Directory(validating: Fixture.join(home, ".cache/rule/source-tools"))
        #expect(Lint.tools(cache: cache, home: home) == underCache)
        #expect(Lint.tools(cache: nil, home: home) == underHome)
        #expect(Lint.tools(cache: "", home: home + "/") == underHome)
        #expect(Lint.tools(cache: "relative", home: nil) == nil)
        #expect(Lint.tools(cache: nil, home: nil) == nil)
    }
#endif
