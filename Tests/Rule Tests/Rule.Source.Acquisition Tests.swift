#if Command
    import File_System
    import Git
    import Rule
    import Rule_Source_Policy
    import Source_Profile
    import Testing

    @testable import Rule_Source

    private struct Toolchain {
        let root: Swift.String
        let bin: Swift.String
        let links: Swift.String

        init(tool: Swift.String, contents: Swift.String) {
            root = Fixture.resolvedTemporaryPath("toolchain-\(Fixture.uniqueName())")
            bin = Fixture.join(root, "usr/bin")
            links = Fixture.join(root, "links")
            #expect(Fixture.makeDirectory(bin))
            #expect(Fixture.makeDirectory(links))
            #expect(Fixture.createFile(Fixture.join(bin, tool), contents: Swift.Array(contents.utf8)))
            #expect(Fixture.link(Fixture.join(links, tool), to: Fixture.join(bin, tool)))
        }

        func remove() { Fixture.discard(root) }
    }

    private let standIn = Rule.Source.Engine.Process { _, _, _, _ in
        .init(status: 127, output: "", diagnostics: "no process is expected")
    }

    private func asset(
        digest: Rule.Source.Profile.Digest
    ) -> Rule.Source.Policy.Asset {
        .init(
            name: "swift-format",
            digest: digest,
            origin: .toolchain(
                release: "swift-6.4.2-RELEASE",
                distribution: "ubuntu24.04",
                executable: "swift-format"
            )
        )
    }

    @Test(.timeLimit(.minutes(1)))
    func `the pinned toolchain tool is taken where it is, through its links, when its digest matches`() async throws {
        let toolchain = Toolchain(tool: "swift-format", contents: "pinned")
        let tool = Fixture.join(toolchain.bin, "swift-format")
        let digest = try Rule.Source.Application.digest(file: "\(tool)")
        let tools = try File.Directory(validating: Fixture.join(toolchain.root, "tools"))

        let acquired = try await Rule.Source.Acquisition(
            process: standIn,
            search: ["relative/ignored", Fixture.join(toolchain.root, "absent"), toolchain.links]
        ).acquire(asset(digest: digest), executable: true, into: tools)

        #expect(Fixture.resolvingSymlinks(acquired.description) == Fixture.resolvingSymlinks(tool))
        #expect(Fixture.lastComponent(of: Fixture.parent(of: acquired.description)) == "bin")
        #expect(!Fixture.exists(tools.description))
        toolchain.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `a toolchain tool with another digest is refused, naming what is pinned`() async throws {
        let toolchain = Toolchain(tool: "swift-format", contents: "another build")
        let actual = try Rule.Source.Application.digest(
            file: File.Path(Fixture.join(toolchain.bin, "swift-format"))
        )
        let pinned = Rule.Source.Profile.Digest(Swift.String(repeating: "a", count: 64))
        let tools = try File.Directory(validating: Fixture.join(toolchain.root, "tools"))

        let error = await #expect(throws: Rule.Error.self) {
            _ = try await Rule.Source.Acquisition(process: standIn, search: [toolchain.links])
                .acquire(asset(digest: pinned), executable: true, into: tools)
        }

        let message = error?.description ?? ""
        #expect(message.contains(actual.hex))
        #expect(message.contains(pinned.hex))
        #expect(message.contains("swift-6.4.2-RELEASE"))
        #expect(message.contains("ubuntu24.04"))
        toolchain.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `the first tool on the search path decides, as it would for the shell`() async throws {
        let first = Toolchain(tool: "swift-format", contents: "first on the path")
        let second = Toolchain(tool: "swift-format", contents: "pinned")
        let digest = try Rule.Source.Application.digest(
            file: File.Path(Fixture.join(second.bin, "swift-format"))
        )
        let tools = try File.Directory(validating: Fixture.join(first.root, "tools"))

        await #expect(throws: Rule.Error.self) {
            _ = try await Rule.Source.Acquisition(process: standIn, search: [first.bin, second.bin])
                .acquire(asset(digest: digest), executable: true, into: tools)
        }
        let acquired = try await Rule.Source.Acquisition(process: standIn, search: [second.bin, first.bin])
            .acquire(asset(digest: digest), executable: true, into: tools)
        #expect(
            Fixture.resolvingSymlinks(acquired.description)
                == Fixture.resolvingSymlinks(Fixture.join(second.bin, "swift-format"))
        )
        first.remove()
        second.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `a search path without the tool is refused`() async throws {
        let toolchain = Toolchain(tool: "swift-build", contents: "not the tool")
        let tools = try File.Directory(validating: Fixture.join(toolchain.root, "tools"))

        let error = await #expect(throws: Rule.Error.self) {
            _ = try await Rule.Source.Acquisition(process: standIn, search: [toolchain.bin])
                .acquire(
                    asset(digest: .init(Swift.String(repeating: "a", count: 64))),
                    executable: true,
                    into: tools
                )
        }

        #expect(error?.description.hasPrefix("no swift-format on PATH") == true)
        toolchain.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `an Xcode application is refused for a toolchain tool`() async throws {
        let toolchain = Toolchain(tool: "swift-format", contents: "pinned")
        let digest = try Rule.Source.Application.digest(
            file: File.Path(Fixture.join(toolchain.bin, "swift-format"))
        )
        let tools = try File.Directory(validating: Fixture.join(toolchain.root, "tools"))

        await #expect(throws: Rule.Error.self) {
            _ = try await Rule.Source.Acquisition(process: standIn, search: [toolchain.bin])
                .acquire(
                    asset(digest: digest),
                    executable: true,
                    xcodeApplication: "/Applications/Xcode_27.2.app",
                    into: tools
                )
        }
        toolchain.remove()
    }

    @Test
    func `the Linux linter runner is given the runtime of the toolchain swift-format is in`() {
        typealias Application = Rule.Source.Application
        #expect(
            Application.runtime(swiftFormat: "/opt/swift/usr/bin/swift-format", on: .linuxX86_64)
                == ["LD_LIBRARY_PATH": "/opt/swift/usr/lib/swift/linux"]
        )
        #expect(Application.runtime(swiftFormat: "/tools/swift-format", on: .linuxX86_64).isEmpty)
        #expect(
            Application.runtime(
                swiftFormat: "/package/.source/tools/swift-format",
                on: .macOSARM64
            ).isEmpty
        )
        #expect(Application.runtime(swiftFormat: "/opt/swift/usr/bin/swift-format", on: nil).isEmpty)
    }

    @Test
    func `an archive member is extracted by the platform's own tool`() {
        let command = Rule.Source.Acquisition.unarchive(
            "/work/archive.zip",
            member: "swiftlint",
            into: File.Directory("/work/contents")
        )
        #if os(macOS)
            #expect(command.executable == "/usr/bin/ditto")
            #expect(command.arguments == ["-x", "-k", "/work/archive.zip", "/work/contents"])
        #else
            #expect(command.executable == "/usr/bin/unzip")
            #expect(command.arguments == ["-q", "-o", "/work/archive.zip", "swiftlint", "-d", "/work/contents"])
        #endif
    }

    @Test(.timeLimit(.minutes(1)))
    func `without a named Xcode, a missing pinned path falls to the installed Xcode whose tool has the pinned digest`() async throws {
        let root = Fixture.resolvedTemporaryPath("applications-\(Fixture.uniqueName())")
        for (name, contents) in [("Xcode-a.app", "another build"), ("Xcode-b.app", "pinned"), ("Other.app", "pinned")] {
            let folder = Fixture.join(root, "\(name)/Contents/bin")
            #expect(Fixture.makeDirectory(folder))
            #expect(Fixture.createFile(Fixture.join(folder, "swift-format"), contents: Swift.Array(contents.utf8)))
        }
        let digest = try Rule.Source.Application.digest(file: "\(Fixture.join(root, "Xcode-b.app/Contents/bin/swift-format"))")
        let pinned = Rule.Source.Policy.Asset(
            name: "swift-format",
            digest: digest,
            origin: .xcode(application: Fixture.join(root, "Xcode_missing.app"), version: "27.2", relativePath: "Contents/bin/swift-format")
        )
        let listing = Rule.Source.Engine.Process { _, _, _, _ in
            .init(status: 0, output: "Other.app\nXcode-a.app\nXcode-b.app\n", diagnostics: "")
        }
        let tools = try File.Directory(validating: Fixture.join(root, "tools"))
        let acquisition = Rule.Source.Acquisition(process: listing)
        #expect(try await acquisition.application(for: pinned, given: nil, in: try File.Directory(validating: root), under: tools) == Fixture.join(root, "Xcode-b.app"))
        #expect(try await acquisition.application(for: pinned, given: "/Applications/Named.app", in: try File.Directory(validating: root), under: tools) == "/Applications/Named.app")
        Fixture.discard(root)
    }
#endif
