import File_System
import Testing

@testable import Institute_Installation
@testable import Institute_Model

enum `Institute.Installation Tests` {}

extension `Institute.Installation Tests` {
    @Suite
    struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
    }
}

extension `Institute.Installation Tests`.Test {
    struct Fixture {
        let base: Swift.String
        let home: File.Directory
        let source: File
        let environmentPath: Swift.String

        init(exposesCommand: Swift.Bool = true) throws {
            base = MainFixtureFiles.temporaryPath(MainFixtureFiles.uniqueName())
            try MainFixtureFiles.createDirectory(base)

            let physical = File.Directory(
                try File.System.Canonical.resolve(try File.Path(base))
            )
            home = physical[directory: "home"]
            let sourceDirectory = physical[directory: "source"]
            source = sourceDirectory[file: "institute"]
            try home.create.recursive()
            try sourceDirectory.create.recursive()
            try source.write.atomic("coordinator-version-one")

            let commandDirectory = home[directory: ".local"][directory: "bin"]
            environmentPath =
                exposesCommand
                ? [commandDirectory.description, "/usr/bin", "/bin"]
                    .joined(separator: Self.pathSeparator)
                : ["/usr/bin", "/bin"].joined(separator: Self.pathSeparator)
        }

        /// The platform's PATH list separator, matching what
        /// `Process.Spawn.Executable.directories(in:)` splits on.
        static var pathSeparator: Swift.String {
            #if os(Windows)
                ";"
            #else
                ":"
            #endif
        }

        var installation: Institute.Installation {
            get throws {
                try Institute.Installation(
                    source: source,
                    home: home,
                    environmentPath: environmentPath
                )
            }
        }

        var command: File {
            home[directory: ".local"][directory: "bin"][file: "institute"]
        }

        var root: File.Directory {
            let share = home[directory: ".local"][directory: "share"]
            let institute = share[directory: "swift-institute"]
            return institute[directory: "institute"]
        }

        func remove() {
            try? MainFixtureFiles.remove(base)
        }

        func contents(of file: File) throws -> Swift.String {
            try MainFixtureFiles.readStrictUTF8(file.description)
        }
    }
}

extension `Institute.Installation Tests`.Test.Unit {
    /// The positive control: a clean account root gains a command whose bytes
    /// live outside SwiftPM's generated build directory.
    @Test
    func `install exposes a durable executable through the account command directory`() throws {
        let fixture = try `Institute.Installation Tests`.Test.Fixture()
        defer { fixture.remove() }
        let installation = try fixture.installation

        try installation.install(recording: "fixture identity")

        #expect(
            try fixture.contents(of: installation.executable)
                == "coordinator-version-one"
        )
        #if os(Windows)
            #expect(installation.executable.stat.isFile)
        #else
            #expect(
                try File.System.Metadata.Permissions(at: installation.executable.path)
                    == .executable
            )
        #endif
        #expect(
            try File.System.Canonical.resolve(installation.command.path)
                == installation.executable.path
        )
    }

    @Test
    func `install records the identity it installed`() throws {
        let fixture = try `Institute.Installation Tests`.Test.Fixture()
        defer { fixture.remove() }
        let installation = try fixture.installation

        try installation.install(recording: "planner one")
        #expect(try fixture.contents(of: installation.identity) == "planner one")

        try installation.install(recording: "planner two")
        #expect(try fixture.contents(of: installation.identity) == "planner two")
    }

    @Test
    func `install refreshes an installation carrying its receipt`() throws {
        let fixture = try `Institute.Installation Tests`.Test.Fixture()
        defer { fixture.remove() }
        let installation = try fixture.installation
        try installation.install(recording: "fixture identity")
        try fixture.source.write.atomic("coordinator-version-two")

        try installation.install(recording: "fixture identity")

        #expect(
            try fixture.contents(of: installation.executable)
                == "coordinator-version-two"
        )
        #expect(
            try File.System.Canonical.resolve(installation.command.path)
                == File.System.Canonical.resolve(installation.executable.path)
        )
    }

    @Test
    func `install verifies paths beneath a symbolic ancestor`() throws {
        let fixture = try `Institute.Installation Tests`.Test.Fixture()
        defer { fixture.remove() }
        let alias = MainFixtureFiles.join(fixture.base, "alias")
        try MainFixtureFiles.createSymbolicLink(alias, toURLOf: fixture.base)
        let home = File.Directory(try File.Path(MainFixtureFiles.join(alias, "home")))
        let commandDirectory = home[directory: ".local"][directory: "bin"]
        let installation = try Institute.Installation(
            source: fixture.source,
            home: home,
            environmentPath: [commandDirectory.description, "/usr/bin", "/bin"]
                .joined(separator: `Institute.Installation Tests`.Test.Fixture.pathSeparator)
        )

        try installation.install(recording: "fixture identity")

        #expect(
            try File.System.Canonical.resolve(installation.command.path)
                == File.System.Canonical.resolve(installation.executable.path)
        )
    }
}

extension `Institute.Installation Tests`.Test.`Edge Case` {
    @Test
    func `install refuses an unmanaged executable before creating managed state`() throws {
        let fixture = try `Institute.Installation Tests`.Test.Fixture()
        defer { fixture.remove() }
        let commandDirectory = fixture.home[directory: ".local"][directory: "bin"]
        try commandDirectory.create.recursive()
        try fixture.command.write.atomic("user-command")
        let installation = try fixture.installation

        #expect(throws: Institute.Error.self) {
            try installation.install(recording: "fixture identity")
        }
        #expect(try fixture.contents(of: fixture.command) == "user-command")
        #expect(!fixture.root.stat.exists)
    }

    @Test
    func `install refuses an unmanaged symbolic link before creating managed state`() throws {
        let fixture = try `Institute.Installation Tests`.Test.Fixture()
        defer { fixture.remove() }
        let foreignDirectory = fixture.home[directory: "elsewhere"]
        let foreign = foreignDirectory[file: "institute"]
        try foreignDirectory.create.recursive()
        try foreign.write.atomic("foreign-command")
        let commandDirectory = fixture.home[directory: ".local"][directory: "bin"]
        try commandDirectory.create.recursive()
        try MainFixtureFiles.createSymbolicLink(atPath: fixture.command.description, destinationPath: foreign.description)
        let installation = try fixture.installation

        #expect(throws: Institute.Error.self) {
            try installation.install(recording: "fixture identity")
        }
        #expect(
            try File.System.Canonical.resolve(fixture.command.path)
                == File.System.Canonical.resolve(foreign.path)
        )
        #expect(!fixture.root.stat.exists)
    }

    @Test
    func `install refuses to adopt an unreceipted installation directory`() throws {
        let fixture = try `Institute.Installation Tests`.Test.Fixture()
        defer { fixture.remove() }
        try fixture.root.create.recursive()
        try fixture.root[file: "local-state"].write.atomic("mine")
        let installation = try fixture.installation

        #expect(throws: Institute.Error.self) {
            try installation.install(recording: "fixture identity")
        }
        #expect(fixture.root[file: "local-state"].stat.isFile)
        #expect(!fixture.command.stat.exists)
    }

    @Test
    func `install refuses a command directory that the shell cannot discover`() throws {
        let fixture = try `Institute.Installation Tests`.Test.Fixture(exposesCommand: false)
        defer { fixture.remove() }
        let installation = try fixture.installation

        #expect(throws: Institute.Error.self) {
            try installation.install(recording: "fixture identity")
        }
        #expect(!fixture.root.stat.exists)
        #expect(!fixture.command.stat.exists)
    }
}

#if !os(Windows)
    extension `Institute.Installation Tests`.Test {
        /// A toolchain with a `swift-format` in `usr/bin` and a Swift runtime
        /// in `usr/lib/swift/linux`, reached on `PATH` through a link, as a
        /// toolchain installed under /opt and exposed from /usr/local/bin is.
        struct Toolchain {
            let exposed: Swift.String
            let runtime: File.Directory

            init(in fixture: Fixture) throws {
                let root = MainFixtureFiles.join(
                    "\(try File.System.Canonical.resolve(try File.Path(fixture.base)))",
                    "toolchain/usr"
                )
                let bin = MainFixtureFiles.join(root, "bin")
                let lib = MainFixtureFiles.join(root, "lib/swift/linux")
                try MainFixtureFiles.createDirectory(bin)
                try MainFixtureFiles.createDirectory(lib)
                _ = MainFixtureFiles.createFile(MainFixtureFiles.join(bin, "swift-format"), contents: [])
                for name in ["libswiftCore.so", "libFoundation.so", "README"] {
                    _ = MainFixtureFiles.createFile(MainFixtureFiles.join(lib, name), contents: [])
                }
                exposed = MainFixtureFiles.join(fixture.base, "exposed")
                try MainFixtureFiles.createDirectory(exposed)
                try MainFixtureFiles.createSymbolicLink(
                    atPath: MainFixtureFiles.join(exposed, "swift-format"),
                    destinationPath: MainFixtureFiles.join(bin, "swift-format")
                )
                runtime = File.Directory(try File.Path(lib))
            }

            func installation(_ fixture: Fixture) throws -> Institute.Installation {
                let commandDirectory = fixture.home[directory: ".local"][directory: "bin"]
                return try Institute.Installation(
                    source: fixture.source,
                    home: fixture.home,
                    environmentPath: [commandDirectory.description, exposed, "/usr/bin", "/bin"]
                        .joined(separator: ":")
                )
            }
        }
    }

    extension `Institute.Installation Tests`.Test.Unit {
        @Test
        func `the runtime is the toolchain's that the swift-format on PATH belongs to`() throws {
            let fixture = try `Institute.Installation Tests`.Test.Fixture()
            defer { fixture.remove() }
            let toolchain = try `Institute.Installation Tests`.Test.Toolchain(in: fixture)

            #expect(try toolchain.installation(fixture).runtime() == toolchain.runtime)
        }

        @Test
        func `the runtime's libraries are linked beside the executable, again on each install`() throws {
            let fixture = try `Institute.Installation Tests`.Test.Fixture()
            defer { fixture.remove() }
            let toolchain = try `Institute.Installation Tests`.Test.Toolchain(in: fixture)
            let installation = try toolchain.installation(fixture)
            let directory = fixture.root[directory: "bin"]

            for _ in 0..<2 {
                try installation.install(recording: "fixture identity")
                try installation.link(runtime: try installation.runtime())
            }

            for name in ["libswiftCore.so", "libFoundation.so"] {
                #expect(
                    try File.System.Canonical.resolve(directory[file: .init(name)].path)
                        == toolchain.runtime[file: .init(name)].path
                )
            }
            #expect(!directory[file: "README"].stat.exists)
        }
    }

    extension `Institute.Installation Tests`.Test.`Edge Case` {
        @Test
        func `no swift-format on PATH names no runtime`() throws {
            let fixture = try `Institute.Installation Tests`.Test.Fixture()
            defer { fixture.remove() }

            let installation = try Institute.Installation(
                source: fixture.source,
                home: fixture.home,
                environmentPath: fixture.home[directory: ".local"][directory: "bin"].description
            )

            #expect(throws: Institute.Error.self) {
                _ = try installation.runtime()
            }
        }

        @Test
        func `a file in place of a runtime link is not replaced`() throws {
            let fixture = try `Institute.Installation Tests`.Test.Fixture()
            defer { fixture.remove() }
            let toolchain = try `Institute.Installation Tests`.Test.Toolchain(in: fixture)
            let installation = try toolchain.installation(fixture)
            try installation.install(recording: "fixture identity")
            let own = fixture.root[directory: "bin"][file: "libswiftCore.so"]
            try own.write.atomic("mine")

            #expect(throws: Institute.Error.self) {
                try installation.link(runtime: toolchain.runtime)
            }
            #expect(try fixture.contents(of: own) == "mine")
        }
    }
#endif
