#if Command
    import Version
    import File_System
    import Git
    import JSON
    import Rule
    import Rule_Source_Policy
    import Rule_Source_Profile
    import Rule_Source_Workspace
    import Source_Profile
    import Source_Repair
    import Source_Report
    import Synchronization
    import Testing

    @testable import Rule_Source

    @Test
    func `Rule source preparation round trips its parse receipt`() throws {
        let preparation = Rule.Source.Preparation(
            policyRevision: "source-enforcement-v3",
            binding: .package(.init(identity: "rule-codes/example@revision", digest: NIST.FIPS.`180-4`.SHA256.digest([]))),
            format: .init(executable: "/tools/swift-format", tool: .init("format-tool"), xcode: "27A9275"),
            lint: .init(executable: "/tools/swiftlint", tool: .init(origin: .published(asset: "swiftlint"), digest: .init("swiftlint-tool"))),
            linter: .init(executable: "/tools/swift-linter", tool: .init(origin: .published(asset: "swift-linter-macos-arm64"), digest: .init("linter-tool"))),
            directory: try File.Directory(validating: "/artifacts/.source"),
            profiles: ["rule": .init("profile-digest")],
            verifiedProfiles: ["rule"]
        )

        let decoded = try Rule.Source.Preparation.deserialize(
            JSON.parse(
                Rule.Source.Preparation.serialize(preparation).serialize(keys: true ? .sorted : .preserved)
            )
        )

        #expect(decoded.format.xcode == "27A9275")

        #expect(decoded.policyRevision == preparation.policyRevision)
        #expect(decoded.binding == preparation.binding)
        #expect(decoded.format.executable == preparation.format.executable)
        #expect(decoded.format.tool == preparation.format.tool)
        #expect(decoded.lint.executable == preparation.lint.executable)
        #expect(decoded.lint.tool.digest == preparation.lint.tool.digest)
        #expect(decoded.lint.tool.origin == .published(asset: "swiftlint"))
        #expect(decoded.linter.executable == preparation.linter.executable)
        #expect(decoded.linter.tool.digest == preparation.linter.tool.digest)
        #expect(decoded.linter.tool.origin == .published(asset: "swift-linter-macos-arm64"))
        #expect(decoded.directory == preparation.directory)
        #expect(decoded.profiles == preparation.profiles)
        #expect(decoded.verifiedProfiles == ["rule"])
    }

    @Test
    func `Rule source preparation binds one exact package subject`() throws {
        let binding = Rule.Source.Preparation.Binding.package(
            .init(identity: "rule-codes/iso-639@revision", digest: NIST.FIPS.`180-4`.SHA256.digest([]))
        )
        let preparation = Rule.Source.Preparation(
            policyRevision: "source-enforcement-v3",
            binding: binding,
            format: .init(executable: "/tools/swift-format", tool: .init("format-tool")),
            lint: .init(executable: "/tools/swiftlint", tool: .init(origin: .local, digest: .init("swiftlint-tool"))),
            linter: .init(executable: "/tools/swift-linter", tool: .init(origin: .local, digest: .init("linter-tool"))),
            directory: try File.Directory(validating: "/package/.source"),
            profiles: [:],
            verifiedProfiles: []
        )

        let decoded = try Rule.Source.Preparation.deserialize(
            JSON.parse(
                Rule.Source.Preparation.serialize(preparation).serialize(keys: true ? .sorted : .preserved)
            )
        )

        #expect(decoded.binding == binding)
    }

    @Test
    func `Rule source preparation rejects receipts without a parse verdict`() throws {
        let preparation = Rule.Source.Preparation(
            policyRevision: "source-enforcement-v3",
            binding: .package(.init(identity: "rule-codes/example@revision", digest: NIST.FIPS.`180-4`.SHA256.digest([]))),
            format: .init(executable: "/tools/swift-format", tool: .init("format-tool")),
            lint: .init(executable: "/tools/swiftlint", tool: .init(origin: .local, digest: .init("swiftlint-tool"))),
            linter: .init(executable: "/tools/swift-linter", tool: .init(origin: .local, digest: .init("linter-tool"))),
            directory: try File.Directory(validating: "/artifacts/.source"),
            profiles: [:],
            verifiedProfiles: []
        )
        var object = try #require(Rule.Source.Preparation.serialize(preparation).dictionary)
        object["verifiedProfiles"] = nil

        #expect(throws: JSON.Error.self) {
            _ = try Rule.Source.Preparation.deserialize(
                JSON.parse(
                    JSON.object(
                        object.keys.sorted().compactMap { key in
                            object[key].map { (key, $0) }
                        }
                    ).serialize(keys: true ? .sorted : .preserved)
                )
            )
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Rule profile verification passes exactly on the engine's silent zero`() async throws {
        let recorded = Mutex<[[Swift.String]]>([])
        let process = Rule.Source.Engine.Process { _, arguments, _, environment in
            recorded.withLock { $0.append(arguments) }
            #expect(environment["SWIFT_LINTER_BUNDLE"] == "rule")
            return .init(status: 0, output: "", diagnostics: "")
        }

        try await Rule.Source.Application.verify(
            profile: "/artifacts/.source/rule-source-linter-profile.json",
            bundle: .rule,
            linterExecutable: "/tools/swift-linter",
            directory: File.Directory("/artifacts/.source"),
            process: process
        )

        #expect(
            recorded.withLock { $0 } == [
                [
                    "--profile",
                    "/artifacts/.source/rule-source-linter-profile.json",
                    "/artifacts/.source",
                ]
            ]
        )
    }

    @Test(.timeLimit(.minutes(1)))
    func `Rule profile verification fails loudly on an engine refusal`() async {
        let process = Rule.Source.Engine.Process { _, _, _, _ in
            .init(
                status: 1,
                output: "",
                diagnostics: "[Lint] error: profile: malformed(\"Type mismatch\")"
            )
        }

        await #expect(throws: Rule.Error.self) {
            try await Rule.Source.Application.verify(
                profile: "/artifacts/.source/rule-source-linter-profile.json",
                bundle: .rule,
                linterExecutable: "/tools/swift-linter",
                directory: File.Directory("/artifacts/.source"),
                process: process
            )
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Xcode source acquisition fails closed on a different Xcode version`() async throws {
        let root = Fixture.temporaryPath(Fixture.uniqueName())
        try Fixture.createDirectory(root)
        defer { try? Fixture.remove(root) }

        let process = Rule.Source.Engine.Process { _, arguments, _, _ in
            .init(
                status: 0,
                output: arguments.contains("CFBundleShortVersionString") ? "27.1" : "27A5228h",
                diagnostics: ""
            )
        }
        let acquisition = Rule.Source.Acquisition(process: process)
        let asset = Rule.Source.Policy.Asset(
            name: "swift-format",
            digest: .init("unused"),
            origin: .xcode(
                application: "/Applications/Synthetic.app",
                version: "27.0",
                relativePath:
                    "Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift-format"
            )
        )

        let destination = try File.Directory(validating: root)
        do throws(Rule.Error) {
            _ = try await acquisition.acquire(
                asset,
                executable: true,
                into: destination
            )
            Issue.record("a different Xcode version was accepted")
        } catch {
            #expect(
                error.description
                    == "pinned Xcode identity mismatch for CFBundleShortVersionString: "
                    + "expected 27.0, observed 27.1"
            )
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Cached Xcode source acquisition still fails closed on a different version`() async throws {
        let root = Fixture.temporaryPath(Fixture.uniqueName())
        try Fixture.createDirectory(root)
        defer { try? Fixture.remove(root) }
        let cached = Fixture.join(root, "swift-format")
        try Fixture.write(bytes: Array("cached tool".utf8), to: cached)

        let process = Rule.Source.Engine.Process { _, arguments, _, _ in
            .init(
                status: 0,
                output: arguments.contains("CFBundleShortVersionString") ? "27.1" : "27A9275",
                diagnostics: ""
            )
        }
        let acquisition = Rule.Source.Acquisition(process: process)
        let asset = Rule.Source.Policy.Asset(
            name: "swift-format",
            digest: try Rule.Source.Application.digest(file: "\(cached)"),
            origin: .xcode(
                application: "/Applications/Synthetic.app",
                version: "27.0",
                relativePath: "Contents/version.plist"
            )
        )

        let directory = try File.Directory(validating: root)
        do throws(Rule.Error) {
            _ = try await acquisition.acquire(
                asset,
                executable: false,
                into: directory
            )
            Issue.record("a cached tool bypassed the Xcode version check")
        } catch {
            #expect(
                error.description
                    == "pinned Xcode identity mismatch for CFBundleShortVersionString: "
                    + "expected 27.0, observed 27.1"
            )
        }
    }

    @Test(
        .timeLimit(.minutes(1)),
        .enabled(if: Fixture.exists("/Applications/Xcode.app/Contents/version.plist")),
        arguments: ["27A9269", "27A9275"]
    )
    func `Xcode source acquisition succeeds across build changes and records the observed build`(
        _ build: Swift.String
    ) async throws {
        let root = Fixture.temporaryPath(Fixture.uniqueName())
        try Fixture.createDirectory(root)
        defer { try? Fixture.remove(root) }
        let source = "/Applications/Xcode.app/Contents/version.plist"
        let bytes = try Fixture.readBytes(source)
        let digest = try Rule.Source.Application.digest(file: "\(source)")
        try Fixture.write(bytes: bytes, to: Fixture.join(root, "swift-format"))

        let process = Rule.Source.Engine.Process { _, arguments, _, _ in
            .init(
                status: 0,
                output: arguments.contains("CFBundleShortVersionString") ? "27.1" : build,
                diagnostics: ""
            )
        }
        let acquisition = Rule.Source.Acquisition(process: process)
        let asset = Rule.Source.Policy.Asset(
            name: "swift-format",
            digest: digest,
            origin: .xcode(
                application: "/Applications/Xcode.app",
                version: "27.1",
                relativePath: "Contents/version.plist"
            )
        )
        let directory = try File.Directory(validating: root)
        let tool = try await acquisition.acquire(asset, executable: false, into: directory)
        #expect(try Fixture.readBytes(tool.description) == bytes)
        let observed = try await acquisition.observedXcodeBuild(of: asset, under: directory)
        #expect(observed == build)
        let preparation = Rule.Source.Preparation(
            policyRevision: "source-enforcement-v3",
            binding: .package(.init(identity: "rule-codes/example@revision", digest: NIST.FIPS.`180-4`.SHA256.digest([]))),
            format: .init(executable: tool.description, tool: digest, xcode: observed),
            lint: .init(executable: "/tools/swiftlint", tool: .init(origin: .local, digest: .init("swiftlint-tool"))),
            linter: .init(executable: "/tools/swift-linter", tool: .init(origin: .local, digest: .init("linter-tool"))),
            directory: try File.Directory(validating: root),
            profiles: [:],
            verifiedProfiles: []
        )
        let decoded = try Rule.Source.Preparation.deserialize(JSON.parse(Rule.Source.Preparation.serialize(preparation).serialize(keys: true ? .sorted : .preserved)))
        #expect(decoded.format.xcode == build)
        #expect(decoded.format.tool == digest)
    }

    @Test(.timeLimit(.minutes(1)))
    func `Xcode source acquisition reports exact identity read failure`() async throws {
        let root = Fixture.temporaryPath(Fixture.uniqueName())
        try Fixture.createDirectory(root)
        defer { try? Fixture.remove(root) }

        let process = Rule.Source.Engine.Process { _, _, _, _ in
            .init(status: 1, output: "", diagnostics: "missing version plist")
        }
        let acquisition = Rule.Source.Acquisition(process: process)
        let asset = Rule.Source.Policy.Asset(
            name: "swift-format",
            digest: .init("unused"),
            origin: .xcode(
                application: "/Applications/Synthetic.app",
                version: "27.0",
                relativePath:
                    "Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift-format"
            )
        )

        let destination = try File.Directory(validating: root)
        do throws(Rule.Error) {
            _ = try await acquisition.acquire(
                asset,
                executable: true,
                into: destination
            )
            Issue.record("unreadable Xcode identity was accepted")
        } catch {
            #expect(
                error.description
                    == "cannot read pinned Xcode identity CFBundleShortVersionString: "
                    + "plutil exited 1: missing version plist"
            )
        }
    }

    @Test
    func `Local source linter snapshot is content addressed and omits its input path from receipt`() throws {
        let root = Fixture.temporaryPath(Fixture.uniqueName())
        let tools = Fixture.join(root, "tools")
        let input = Fixture.join(root, "developer-build")
        try Fixture.createDirectory(tools)
        try Fixture.write(bytes: Array("local-linter".utf8), to: input)
        try Fixture.setPermissions(input, posix: 0o755)
        defer { try? Fixture.remove(root) }

        let process = Rule.Source.Engine.Process { _, _, _, _ in
            .init(status: 0, output: "", diagnostics: "")
        }
        let acquisition = Rule.Source.Acquisition(process: process)
        let snapshot = try acquisition.snapshot(
            executable: try File.Path(input),
            name: "swift-linter",
            into: try File.Directory(validating: tools)
        )
        let preparation = Rule.Source.Preparation(
            policyRevision: "source-enforcement-v3",
            binding: .package(.init(identity: "rule-codes/example@revision", digest: NIST.FIPS.`180-4`.SHA256.digest([]))),
            format: .init(executable: "/tools/swift-format", tool: .init("format-tool")),
            lint: .init(executable: "/tools/swiftlint", tool: .init(origin: .local, digest: .init("swiftlint-tool"))),
            linter: .init(executable: snapshot.file.description, tool: .init(origin: .local, digest: snapshot.digest)),
            directory: try File.Directory(validating: root),
            profiles: [:],
            verifiedProfiles: []
        )
        let receipt = Rule.Source.Preparation.serialize(preparation).serialize(keys: true ? .sorted : .preserved)

        #expect(snapshot.file.path.components.last?.string == "swift-linter-local-\(snapshot.digest.hex)")
        #expect(try Fixture.readBytes(snapshot.file.description) == Array("local-linter".utf8))
        #if os(Windows)
            #expect(snapshot.file.stat.isFile)
        #else
            #expect(
                try Fixture.posixPermissions(snapshot.file.description) == 0o755
            )
        #endif
        #expect(receipt.contains("\"kind\":\"local\""))
        #expect(!receipt.contains(input))
        let decoded = try Rule.Source.Preparation.deserialize(JSON.parse(receipt))
        #expect(decoded.linter.tool.origin == .local)
        #expect(decoded.linter.tool.digest == snapshot.digest)
        #expect(decoded.linter.executable == snapshot.file.description)
    }

    @Test
    func `Local source linter snapshot refuses missing non-file and non-executable inputs`() throws {
        let root = Fixture.temporaryPath(Fixture.uniqueName())
        let tools = Fixture.join(root, "tools")
        let directoryInput = Fixture.join(root, "directory")
        let nonExecutable = Fixture.join(root, "non-executable")
        try Fixture.createDirectory(tools)
        try Fixture.createDirectory(directoryInput)
        try Fixture.write(bytes: Array("bytes".utf8), to: nonExecutable)
        try Fixture.setPermissions(nonExecutable, posix: 0o644)
        defer { try? Fixture.remove(root) }

        let process = Rule.Source.Engine.Process { _, _, _, _ in
            .init(status: 0, output: "", diagnostics: "")
        }
        let acquisition = Rule.Source.Acquisition(process: process)
        let destination = try File.Directory(validating: tools)

        #expect(throws: Rule.Error.self) {
            _ = try acquisition.snapshot(
                executable: try File.Path(Fixture.join(root, "missing")),
                name: "swift-linter",
                into: destination
            )
        }
        #expect(throws: Rule.Error.self) {
            _ = try acquisition.snapshot(
                executable: try File.Path(directoryInput),
                name: "swift-linter",
                into: destination
            )
        }
        #if os(Windows)
            let accepted = try acquisition.snapshot(
                executable: try File.Path(nonExecutable),
                name: "swift-linter",
                into: destination
            )
            #expect(accepted.file.stat.isFile)
        #else
            #expect(throws: Rule.Error.self) {
                _ = try acquisition.snapshot(
                    executable: try File.Path(nonExecutable),
                    name: "swift-linter",
                    into: destination
                )
            }
        #endif
    }

    @Test
    func `Different local source linter bytes change tool and profile identity`() throws {
        let root = Fixture.temporaryPath(Fixture.uniqueName())
        let tools = Fixture.join(root, "tools")
        let first = Fixture.join(root, "first")
        let second = Fixture.join(root, "second")
        try Fixture.createDirectory(tools)
        try Fixture.write(bytes: Array("first-linter".utf8), to: first)
        try Fixture.write(bytes: Array("second-linter".utf8), to: second)
        try Fixture.setPermissions(first, posix: 0o755)
        try Fixture.setPermissions(second, posix: 0o755)
        defer { try? Fixture.remove(root) }

        let process = Rule.Source.Engine.Process { _, _, _, _ in
            .init(status: 0, output: "", diagnostics: "")
        }
        let acquisition = Rule.Source.Acquisition(process: process)
        let destination = try File.Directory(validating: tools)
        let firstSnapshot = try acquisition.snapshot(
            executable: try File.Path(first),
            name: "swift-linter",
            into: destination
        )
        let secondSnapshot = try acquisition.snapshot(
            executable: try File.Path(second),
            name: "swift-linter",
            into: destination
        )
        let policy = Rule.Source.Policy.current
        let rules = Rule.Source.Bundle.rule.rules
        let firstProfile = policy.profile(
            format: (executable: "/tools/swift-format", tool: .init("format"), configuration: "/profile/.swift-format"),
            lint: (executable: "/tools/swiftlint", tool: .init("swiftlint"), configuration: "/profile/.swiftlint.yml"),
            linter: (executable: firstSnapshot.file.description, tool: firstSnapshot.digest, configuration: "/profile/rule-source-linter-profile.json"),
            bundle: .rule,
            linterRules: rules
        )
        let secondProfile = policy.profile(
            format: (executable: "/tools/swift-format", tool: .init("format"), configuration: "/profile/.swift-format"),
            lint: (executable: "/tools/swiftlint", tool: .init("swiftlint"), configuration: "/profile/.swiftlint.yml"),
            linter: (executable: secondSnapshot.file.description, tool: secondSnapshot.digest, configuration: "/profile/rule-source-linter-profile.json"),
            bundle: .rule,
            linterRules: rules
        )

        #expect(firstSnapshot.digest != secondSnapshot.digest)
        #expect(firstSnapshot.file.description != secondSnapshot.file.description)
        #expect(firstProfile.digest != secondProfile.digest)
    }

    @Test(.timeLimit(.minutes(1)))
    func `Source measurement refuses a tampered local linter snapshot`() async throws {
        let root = Fixture.temporaryPath(Fixture.uniqueName())
        let format = Fixture.join(root, "swift-format")
        let swiftLint = Fixture.join(root, "swiftlint")
        let linter = Fixture.join(root, "swift-linter-local")
        try Fixture.createDirectory(root)
        try Fixture.write(bytes: Array("format".utf8), to: format)
        try Fixture.write(bytes: Array("swiftlint".utf8), to: swiftLint)
        try Fixture.write(bytes: Array("linter".utf8), to: linter)
        defer { try? Fixture.remove(root) }
        let package = Fixture.join(root, "package")
        try Fixture.createDirectory(package)
        try Fixture.write(
            bytes: Array("// swift-tools-version: 6.4\n".utf8),
            to: Fixture.join(package, "Package.swift")
        )
        let subject = try Rule.Source.Workspace.subject(
            identity: "rule-codes/example",
            root: File.Directory(try File.Path(package)),
            paths: ["Package.swift"]
        )

        let preparation = Rule.Source.Preparation(
            policyRevision: Rule.Source.Policy.current.revision,
            binding: .package(subject.binding),
            format: .init(executable: format, tool: try Rule.Source.Application.digest(file: "\(format)")),
            lint: .init(executable: swiftLint, tool: .init(origin: .local, digest: try Rule.Source.Application.digest(file: "\(swiftLint)"))),
            linter: .init(executable: linter, tool: .init(origin: .local, digest: try Rule.Source.Application.digest(file: "\(linter)"))),
            directory: try File.Directory(validating: root),
            profiles: [:],
            verifiedProfiles: []
        )
        try Fixture.write(bytes: Array("tampered".utf8), to: linter)
        let report = try await Rule.Source.Application().measure(
            subject: subject,
            bundle: .rule,
            preparation: preparation
        )

        #expect(report.references.contains { $0.code == "stale-tool" })
    }

    @Test(.timeLimit(.minutes(1)))
    func `Xcode source acquisition reports the observed build for the receipt`() async throws {
        let root = Fixture.temporaryPath(Fixture.uniqueName())
        try Fixture.createDirectory(root)
        defer { try? Fixture.remove(root) }

        let process = Rule.Source.Engine.Process { _, arguments, _, _ in
            .init(
                status: 0,
                output: arguments.contains("ProductBuildVersion") ? "27A9275" : "27.1",
                diagnostics: ""
            )
        }
        let acquisition = Rule.Source.Acquisition(process: process)
        let asset = Rule.Source.Policy.Asset(
            name: "swift-format",
            digest: .init("unused"),
            origin: .xcode(
                application: "/Applications/Synthetic.app",
                version: "27.1",
                relativePath:
                    "Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift-format"
            )
        )

        let build = try await acquisition.observedXcodeBuild(
            of: asset,
            under: try File.Directory(validating: root)
        )
        #expect(build == "27A9275")
    }

    @Test(.timeLimit(.minutes(1)), .enabled(if: Fixture.exists("/Applications/Xcode.app/Contents/version.plist")))
    func `Xcode source acquisition fails closed on a different tool digest`() async throws {
        let root = Fixture.temporaryPath(Fixture.uniqueName())
        try Fixture.createDirectory(root)
        defer { try? Fixture.remove(root) }

        let process = Rule.Source.Engine.Process { _, _, _, _ in
            .init(status: 0, output: "27.1", diagnostics: "")
        }
        let acquisition = Rule.Source.Acquisition(process: process)
        let cached = Fixture.join(root, "swift-format")
        try Fixture.write(bytes: Array("cached tool".utf8), to: cached)
        let asset = Rule.Source.Policy.Asset(
            name: "swift-format",
            digest: try Rule.Source.Application.digest(file: "\(cached)"),
            origin: .xcode(
                application: "/Applications/Xcode.app",
                version: "27.1",
                relativePath: "Contents/version.plist"
            )
        )

        let destination = try File.Directory(validating: root)
        do throws(Rule.Error) {
            _ = try await acquisition.acquire(
                asset,
                executable: false,
                into: destination
            )
            Issue.record("a tool with a different digest was accepted")
        } catch {
            #expect(error.description.hasPrefix("source asset swift-format hashes to "))
        }
    }
#endif
