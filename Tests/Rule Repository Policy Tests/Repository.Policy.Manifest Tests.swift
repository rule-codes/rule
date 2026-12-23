#if Command
    import Foundation
    import Git
    import Package_Manager
    import Package_Manager_Model
    import Rule
    import Rule_Repository_Policy
    import Testing

    extension Rule.Repository.Policy.Manifest {
        @Suite
        struct Test {
            static func manifest(depending url: String) -> String {
                """
                // swift-tools-version: 6.0
                import PackageDescription
                let package = Package(
                    name: "fixture",
                    dependencies: [
                        .package(url: "\(url)", branch: "main")
                    ]
                )
                """
            }

            static func checkout(_ files: [String: String]) throws -> URL {
                let root = FileManager.default.temporaryDirectory
                    .appending(path: "manifest-fixture-\(UUID().uuidString)")
                try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
                for (name, text) in files {
                    try Data(text.utf8).write(to: root.appending(path: name))
                }
                return root
            }

            @Test(.timeLimit(.minutes(1)))
            func `reading collects root manifests in name order and Package.resolved`() throws {
                let root = try Self.checkout([
                    "Package@swift-6.0.swift": Self.manifest(depending: "https://github.com/a/swift-y.git"),
                    "Package.swift": Self.manifest(depending: "https://github.com/a/swift-x.git"),
                    "Package.resolved": "{}",
                    "README.md": "not a manifest",
                ])
                defer { try? FileManager.default.removeItem(at: root) }

                let manifest = try Rule.Repository.Policy.Manifest.read(at: root.path)

                #expect(manifest.documents.map(\.name) == ["Package.swift", "Package@swift-6.0.swift"])
                #expect(manifest.resolved == "{}")
                #expect(manifest.dependencies.count == 2)
            }

            @Test(.timeLimit(.minutes(1)))
            func `one identity at two addresses anywhere in the graph is fatal`() throws {
                let root = try Self.checkout(["Package.swift": Self.manifest(depending: "https://github.com/rule-codes/geometry")])
                defer { try? FileManager.default.removeItem(at: root) }
                let checkout = root.appending(path: ".build/checkouts/performer")
                try FileManager.default.createDirectory(at: checkout, withIntermediateDirectories: true)
                try Data(Self.manifest(depending: "https://github.com/coenttb/geometry.git").utf8)
                    .write(to: checkout.appending(path: "Package.swift"))
                let sibling = root.appending(path: "Nested/leaf")
                try FileManager.default.createDirectory(at: sibling, withIntermediateDirectories: true)
                try Data(Self.manifest(depending: "https://github.com/rule-codes/geometry").utf8)
                    .write(to: sibling.appending(path: "Package.swift"))

                let manifest = try Rule.Repository.Policy.Manifest.read(at: root.path)
                let findings = try manifest.findings(identityOf: .init(owner: "rule-codes", name: "fixture"))

                #expect(manifest.graph.map(\.name) == [".build/checkouts/performer/Package.swift"])
                #expect(findings.count == 1)
                #expect(findings.first?.identity == "geometry")
                #expect(findings.first?.disposition == .fatal)
                #expect(findings.first?.entries.map(\.document).sorted() == [".build/checkouts/performer/Package.swift", "Package.swift"])
            }

            @Test(.timeLimit(.minutes(1)))
            func `a path dependency's manifest is followed`() throws {
                let root = try Self.checkout([
                    "Package.swift": """
                    // swift-tools-version: 6.0
                    import PackageDescription
                    let package = Package(
                        name: "fixture-app",
                        dependencies: [
                            .package(name: "fixture", path: "Root"),
                            .package(url: "https://github.com/rule-codes/geometry", branch: "main"),
                        ]
                    )
                    """
                ])
                defer { try? FileManager.default.removeItem(at: root) }
                let dependency = root.appending(path: "Root")
                try FileManager.default.createDirectory(at: dependency, withIntermediateDirectories: true)
                try Data(Self.manifest(depending: "https://github.com/rule-codes/geometry-old").utf8)
                    .write(to: dependency.appending(path: "Package.swift"))

                let manifest = try Rule.Repository.Policy.Manifest.read(at: root.path)

                #expect(manifest.graph.map(\.name) == ["Root/Package.swift"])
                #expect(try manifest.findings(identityOf: .init(owner: "rule-codes", name: "fixture")).isEmpty)
            }

            @Test(.timeLimit(.minutes(1)))
            func `an unreadable root is refused`() {
                let missing = FileManager.default.temporaryDirectory
                    .appending(path: "manifest-missing-\(UUID().uuidString)").path
                #expect(throws: Rule.Repository.Policy.Manifest.Error.unreadableRoot(missing)) {
                    try Rule.Repository.Policy.Manifest.read(at: missing)
                }
            }

            @Test
            func `swift-html-prism is exempt from the identity rule`() throws {
                let manifest = Rule.Repository.Policy.Manifest(
                    documents: [
                        .init(
                            name: "Package.swift",
                            source: Self.manifest(depending: "https://github.com/a/swift-x.git")
                        ),
                        .init(
                            name: "Package@swift-6.0.swift",
                            source: Self.manifest(depending: "https://github.com/b/swift-x.git")
                        ),
                    ],
                    resolved: nil
                )

                #expect(try !manifest.findings(identityOf: .init(owner: "owner", name: "swift-other")).isEmpty)
                #expect(try manifest.findings(identityOf: .init(owner: "owner", name: "swift-html-prism")).isEmpty)
            }

            @Test
            func `an unreadable Package.resolved throws instead of passing with no pins`() {
                let manifest = Rule.Repository.Policy.Manifest(documents: [], resolved: "not json")
                #expect(throws: Package.Manifest.Identity.Conflict.Error.self) {
                    try manifest.findings(identityOf: .init(owner: "owner", name: "swift-other"))
                }
            }
        }
    }
#endif
