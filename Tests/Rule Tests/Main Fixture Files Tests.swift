#if Command
    import Git
    import Testing

    @Test
    func `The fixture git runner launches the git the client resolves`() throws {
        let directory = Fixture.temporaryPath(Fixture.uniqueName())
        try Fixture.createDirectory(directory)

        try Fixture.gitRequiringSuccess(["init", "--quiet"], in: directory)
        try Fixture.gitRequiringSuccess(["rev-parse", "--git-dir"], in: directory)

        try Fixture.remove(directory)
    }

    @Test
    func `A failing fixture git command reports its arguments, status and stderr`() throws {
        let directory = Fixture.temporaryPath(Fixture.uniqueName())
        try Fixture.createDirectory(directory)
        try Fixture.gitRequiringSuccess(["init", "--quiet"], in: directory)

        let fault = #expect(throws: Fixture.Fault.self) {
            try Fixture.gitRequiringSuccess(["rev-parse", "--verify", "refs/heads/absent"], in: directory)
        }
        let failure = fault?.underlying as? Fixture.Failure

        #expect(failure?.arguments == ["rev-parse", "--verify", "refs/heads/absent"])
        #expect(failure?.status != 0)
        #expect(failure?.output.isEmpty == false)
        try Fixture.remove(directory)
    }

    @Test
    func `A fixture git commit, which flushes its standard output, succeeds`() throws {
        let directory = Fixture.temporaryPath(Fixture.uniqueName())
        try Fixture.createDirectory(directory)
        try Fixture.gitRequiringSuccess(["init", "--quiet"], in: directory)
        try Fixture.gitRequiringSuccess(["config", "user.email", "fixture@swift.institute"], in: directory)
        try Fixture.gitRequiringSuccess(["config", "user.name", "Fixture"], in: directory)
        try Fixture.write("committed\n", toFile: Fixture.join(directory, "Fixture.txt"))
        try Fixture.gitRequiringSuccess(["add", "Fixture.txt"], in: directory)

        try Fixture.gitRequiringSuccess(["commit", "-m", "fixture"], in: directory)

        try Fixture.gitRequiringSuccess(["rev-parse", "--verify", "HEAD"], in: directory)
        try Fixture.remove(directory)
    }

    @Test
    func `Fixture writes rewrite a file in place, never through a renamed temporary`() throws {
        let directory = Fixture.temporaryPath(Fixture.uniqueName())
        try Fixture.createDirectory(directory)
        let path = Fixture.join(directory, "Fixture.txt")
        try Fixture.write("first\n", toFile: path)
        let before = try Fixture.fileNumber(path)

        try Fixture.write("second\n", toFile: path)
        try Fixture.write(bytes: Swift.Array("third\n".utf8), to: path)

        #expect(try Fixture.fileNumber(path) == before)
        #expect(try Fixture.readStrictUTF8(path) == "third\n")
        try Fixture.remove(directory)
    }
#endif
