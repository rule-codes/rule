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
            ("Tests/Package.swift", "// swift-tools-version: 6.4\nimport PackageDescription\nlet package = Package(name: \"testing\")\n"),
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
#endif
