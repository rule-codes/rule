#if Command
    import Git
    import Rule
    import Rule_Repository_Policy
    import Testing

    extension Rule.Repository.Policy.Symlink {
        @Suite
        struct Test {
            @Test
            func `only missing targets are findings`() throws {
                let root = Fixture()
                try root.createDirectory()
                defer { root.remove() }

                #expect(root.createEmptyTarget())
                try root.linkLiveToTarget()
                try root.linkBrokenToMissing()

                let findings = try Rule.Repository.Policy.Symlink.findings(at: root.path)

                #expect(findings.map { "\($0.path)" } == ["broken"])
            }
        }
    }
#endif
