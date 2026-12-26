#if Command
    import File_System
    import Git
    import Rule
    import Rule_Source_Workspace
    import Source_Measurement
    import Testing

    @Test
    func `Rule source subject includes every Swift file outside build products`() throws {
        let root = Fixture.temporaryPath(Fixture.uniqueName())
        defer { try? Fixture.remove(root) }
        for directory in ["Sources", "Tests/Unit", "Tests/Support", ".workspace/Member/Sources"] {
            try Fixture.createDirectory(Fixture.join(root, directory))
        }
        for (path, contents) in [
            ("Package.swift", "// swift-tools-version: 6.4\n"),
            ("Sources/A.swift", "public enum A {}\n"),
            ("Tests/Unit/A Tests.swift", "import Testing\n"),
            ("Tests/Support/Fixture.swift", "struct Fixture {}\n"),
            (".workspace/Member/Sources/Residue.swift", "public enum Residue {}\n"),
        ] {
            try Fixture.write(bytes: Array(contents.utf8), to: Fixture.join(root, path))
        }
        let subject = try Rule.Source.Workspace.subject(
            identity: "rule-codes/example",
            root: File.Directory(try File.Path(root)),
            paths: [
                "Package.swift",
                "Sources/A.swift",
                "Tests/Unit/A Tests.swift",
                "Tests/Support/Fixture.swift",
            ]
        )

        #expect(
            subject.paths(of: .swift) == [
                "Package.swift",
                "Sources/A.swift",
                "Tests/Support/Fixture.swift",
                "Tests/Unit/A Tests.swift",
            ]
        )
    }

    @Test
    func `Rule source subject excludes descendant package ownership`() throws {
        let root = Fixture.temporaryPath(Fixture.uniqueName())
        defer { try? Fixture.remove(root) }
        for directory in ["Sources", "Tests/Nested", "TestsSibling"] {
            try Fixture.createDirectory(Fixture.join(root, directory))
        }
        for (path, contents) in [
            ("Package.swift", "// swift-tools-version: 6.4\n"),
            ("Package@swift-6.4.swift", "// swift-tools-version: 6.4\n"),
            ("Sources/Owned.swift", "public enum Owned {}\n"),
            ("Tests/Package.swift", "// swift-tools-version: 6.4\nimport PackageDescription\nlet package = Package(name: \"testing\", targets: [.testTarget(name: \"Nested\", path: \"Nested\")])\n"),
            ("Tests/Nested/Nested.swift", "public enum Nested {}\n"),
            ("TestsSibling/Owned.swift", "public enum Sibling {}\n"),
        ] {
            try Fixture.write(bytes: Array(contents.utf8), to: Fixture.join(root, path))
        }
        let subject = try Rule.Source.Workspace.subject(
            identity: "rule-codes/example",
            root: File.Directory(try File.Path(root)),
            paths: [
                "Package.swift",
                "Package@swift-6.4.swift",
                "Sources/Owned.swift",
                "Tests/Package.swift",
                "Tests/Nested/Nested.swift",
                "TestsSibling/Owned.swift",
            ]
        )

        #expect(
            subject.paths(of: .swift) == [
                "Package.swift",
                "Package@swift-6.4.swift",
                "Sources/Owned.swift",
                "TestsSibling/Owned.swift",
            ]
        )
    }

    @Test
    func `Rule source subject keeps a Package.swift that is not a manifest`() throws {
        let root = Fixture.temporaryPath(Fixture.uniqueName())
        defer { try? Fixture.remove(root) }
        for directory in ["Sources/Package", "Tests/Fixtures/plain"] {
            try Fixture.createDirectory(Fixture.join(root, directory))
        }
        for (path, contents) in [
            ("Package.swift", "// swift-tools-version: 6.4\nimport PackageDescription\n"),
            ("Sources/Package/Package.swift", "public enum Package {}\n"),
            ("Sources/Package/Name.swift", "extension Package { public enum Name {} }\n"),
            ("Tests/Fixtures/plain/Package.swift", "// swift-tools-version: 6.3\n"),
            ("Tests/Fixtures/plain/Fixture.swift", "public enum Fixture {}\n"),
        ] {
            try Fixture.write(bytes: Array(contents.utf8), to: Fixture.join(root, path))
        }
        let subject = try Rule.Source.Workspace.subject(
            identity: "rule-codes/example",
            root: File.Directory(try File.Path(root)),
            paths: [
                "Package.swift",
                "Sources/Package/Name.swift",
                "Sources/Package/Package.swift",
                "Tests/Fixtures/plain/Fixture.swift",
                "Tests/Fixtures/plain/Package.swift",
            ]
        )

        #expect(
            subject.paths(of: .swift) == [
                "Package.swift",
                "Sources/Package/Name.swift",
                "Sources/Package/Package.swift",
                "Tests/Fixtures/plain/Fixture.swift",
                "Tests/Fixtures/plain/Package.swift",
            ]
        )
    }

    private func subject(_ files: [(path: Swift.String, contents: Swift.String)], of identity: Swift.String) throws -> Rule.Source.Subject {
        let root = Fixture.temporaryPath(Fixture.uniqueName())
        defer { try? Fixture.remove(root) }
        for (path, contents) in files {
            let file = Fixture.join(root, path)
            try Fixture.createDirectory(Swift.String(file[..<file.lastIndex(of: "/")!]))
            try Fixture.write(bytes: Array(contents.utf8), to: file)
        }
        return try Rule.Source.Workspace.subject(
            identity: identity,
            root: File.Directory(try File.Path(root)),
            paths: files.map(\.path)
        )
    }

    private let manifest = "// swift-tools-version: 6.4\nimport PackageDescription\n"

    @Test
    func `A manifest in Tests takes away only the files of its own targets, and a declared control stays the outer package's`() throws {
        let controls = [
            "Double Consume Output", "Escape Borrowed Output", "Mutate Backing With Live Output",
            "Mutate Cursor With Live Output", "Valid Borrowed Replay", "Valid Owned Replay",
        ].map { "Tests/Cursor Tests/Fixtures/\($0).swift" }
        let outer = manifest + "let package = Package(name: \"cursor\", targets: [.testTarget(name: \"Cursor Tests\")])\n"
        let nested =
            manifest
            + "let package = Package(name: \"testing\", targets: [\n"
            + ".testTarget(name: \"Cursor Integration Tests\", path: \"Cursor Integration Tests\")])\n"
        let subject = try subject(
            [
                ("Package.swift", outer),
                ("Tests/Package.swift", nested),
                ("Tests/Allocations/Cursor/Cursor Allocations Tests.swift", "enum Counted {}\n"),
                ("Tests/Cursor Integration Tests/Member Tests.swift", "enum Member {}\n"),
                ("Tests/Cursor Tests/Cursor Tests.swift", "enum Outer {}\n"),
            ] + controls.map { ($0, "enum Control {}\n") },
            of: "rule-codes/cursor"
        )

        #expect(
            subject.governed.paths(of: .swift) == [
                "Package.swift",
                "Tests/Allocations/Cursor/Cursor Allocations Tests.swift",
                "Tests/Cursor Tests/Cursor Tests.swift",
            ]
        )
        #expect(subject.artifacts.count == 3 + controls.count)
    }

    @Test
    func `A fixture package keeps the files of its targets in their standard folders`() throws {
        let nested =
            manifest
            + "let package = Package(name: \"fixture\", targets: [.target(name: \"Alone\"), .testTarget(name: \"Alone Tests\")])\n"
        let subject = try subject(
            [
                ("Package.swift", manifest),
                ("Tests/Outer Tests/Fixtures/Alone/Package.swift", nested),
                ("Tests/Outer Tests/Fixtures/Alone/Sources/Alone.swift", "enum Alone {}\n"),
                ("Tests/Outer Tests/Fixtures/Alone/Tests/Alone Tests/Alone Tests.swift", "enum Alone {}\n"),
                ("Tests/Outer Tests/Outer Tests.swift", "enum Outer {}\n"),
            ],
            of: "rule-codes/example"
        )

        #expect(subject.paths(of: .swift) == ["Package.swift", "Tests/Outer Tests/Outer Tests.swift"])
    }

    @Test
    func `A leaf beside the package's own folders keeps every file in its folder`() throws {
        let leaf = manifest + "let package = Package(name: \"example-app\", targets: [.target(name: \"Example App\")])\n"
        let subject = try subject(
            [
                ("Package.swift", manifest),
                ("Sources/Example.swift", "enum Example {}\n"),
                ("example-app/Package.swift", leaf),
                ("example-app/App/Main.swift", "enum Main {}\n"),
            ],
            of: "rule-works/example"
        )

        #expect(subject.paths(of: .swift) == ["Package.swift", "Sources/Example.swift"])
    }
#endif
