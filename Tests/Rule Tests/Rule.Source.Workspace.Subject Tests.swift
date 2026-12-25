#if Command
    import File_System
    import Git
    import Git_Client
    import Rule
    import Rule_Source_Workspace
    import Source_Measurement
    import Testing

    @Test
    func `Package source subject binds the exact clean revision`() throws {
        let fixture = try sourcePackageFixture()
        defer { try? Fixture.remove(fixture.root) }

        let subject = try Rule.Source.Workspace.subject(
            repository: .init(owner: "rule-codes", name: "example"),
            revision: fixture.revision,
            root: fixture.root
        )

        #expect(subject.identity == "rule-codes/example@\(fixture.revision)")
    }

    @Test
    func `Package source subject refuses a claimed revision that is not HEAD`() throws {
        let fixture = try sourcePackageFixture()
        defer { try? Fixture.remove(fixture.root) }

        #expect(throws: Rule.Error.self) {
            _ = try Rule.Source.Workspace.subject(
                repository: .init(owner: "rule-codes", name: "example"),
                revision: try Git.Object.ID(Swift.String(repeating: "0", count: 40)),
                root: fixture.root
            )
        }
    }

    @Test
    func `Package source subject refuses changes outside the claimed revision`() throws {
        let fixture = try sourcePackageFixture()
        defer { try? Fixture.remove(fixture.root) }
        try Fixture.write("// changed\n", toURLPath: Fixture.join(fixture.root, "Package.swift"))

        #expect(throws: Rule.Error.self) {
            _ = try Rule.Source.Workspace.subject(
                repository: .init(owner: "rule-codes", name: "example"),
                revision: fixture.revision,
                root: fixture.root
            )
        }
    }

    @Test
    func `A working tree subject leaves out a tracked file that was removed`() throws {
        let fixture = try sourcePackageFixture()
        defer { try? Fixture.remove(fixture.root) }
        try Fixture.remove(Fixture.join(fixture.root, "Sources/Example.swift"))

        let subject = try Rule.Source.Workspace.subject(identity: "working tree", root: fixture.root)

        #expect(subject.artifacts.map(\.path) == ["Package.swift"])
    }

    @Test
    func `A fork's subject leaves out its upstream's Tests directory`() throws {
        let fixture = try sourcePackageFixture()
        defer { try? Fixture.remove(fixture.root) }
        try Fixture.createDirectory(Fixture.join(fixture.root, "Tests/ExampleTests"))
        try Fixture.write("import XCTest\n", toURLPath: Fixture.join(fixture.root, "Tests/ExampleTests/ExampleTests.swift"))
        let paths = ["Package.swift", "Sources/Example.swift", "Tests/ExampleTests/ExampleTests.swift"]
        let root = File.Directory(try File.Path(fixture.root))

        let fork = try Rule.Source.Workspace.subject(identity: "rule-forks/example@HEAD", root: root, paths: paths)
        let library = try Rule.Source.Workspace.subject(identity: "rule-codes/example@HEAD", root: root, paths: paths)

        #expect(fork.artifacts.map(\.path) == ["Package.swift", "Sources/Example.swift"])
        #expect(library.artifacts.map(\.path.description) == paths)
    }

    @Test
    func `A fork's subject leaves out a link among its upstream's sources, and a library's refuses one`() throws {
        let fixture = try sourcePackageFixture()
        defer { try? Fixture.remove(fixture.root) }
        try Fixture.createSymbolicLink(
            atPath: Fixture.join(fixture.root, "Sources/Linked.swift"),
            destinationPath: "Example.swift"
        )
        let paths = ["Package.swift", "Sources/Example.swift", "Sources/Linked.swift"]
        let root = File.Directory(try File.Path(fixture.root))

        let fork = try Rule.Source.Workspace.subject(identity: "rule-forks/example@HEAD", root: root, paths: paths)

        #expect(fork.artifacts.map(\.path) == ["Package.swift", "Sources/Example.swift"])
        #expect(throws: Rule.Error.self) {
            try Rule.Source.Workspace.subject(identity: "rule-codes/example@HEAD", root: root, paths: paths)
        }
    }

    private func sourcePackageFixture() throws(Fixture.Fault) -> (root: Swift.String, revision: Git.Object.ID) {
        do {
            let rootName = Fixture.uniqueName()
            let root = Fixture.temporaryPath(rootName)
            try Fixture.createDirectory(Fixture.join(root, "Sources"))
            try Fixture.write("// swift-tools-version: 6.4\n", toURLPath: Fixture.join(root, "Package.swift"))
            try Fixture.write("public enum Example {}\n", toURLPath: Fixture.join(root, "Sources/Example.swift"))
            let git = Git.Client()
            let directory = try File.Path(root)
            try git.initialize(at: directory, worktree: false ? .omitted : .created)
            try Fixture.gitRequiringSuccess(["config", "user.email", "workspace@swift.institute"], inTemporary: rootName)
            try Fixture.gitRequiringSuccess(["config", "user.name", "Rule Tests"], inTemporary: rootName)
            try Fixture.gitRequiringSuccess(["add", "Package.swift", "Sources/Example.swift"], inTemporary: rootName)
            try Fixture.gitRequiringSuccess(["commit", "-m", "Fixture package"], inTemporary: rootName)
            return (root, try git.head(at: directory))
        } catch {
            throw Fixture.Fault(error)
        }
    }
#endif
