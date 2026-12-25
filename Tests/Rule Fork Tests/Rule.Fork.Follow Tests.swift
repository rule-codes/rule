#if Command
    import Git
    import Package_Manager_Model
    import Path
    import Rule
    import Testing

    @testable import Rule_Fork

    @Suite struct `Rule.Fork.Follow Tests` {
        typealias Follow = Rule.Fork.Follow

        static let folders = Follow.Folders(tests: ["Tests/BoxTests"], sources: ["Sources/Box", "Sources/CBox"])

        static func files(_ contents: [Git.Path: Swift.String]) -> [Git.Path: Follow.File] {
            contents.mapValues { .init(mode: "100644", object: $0) }
        }

        static func follow(
            fork: [Git.Path: Swift.String],
            from base: [Git.Path: Swift.String],
            to tag: [Git.Path: Swift.String]
        ) -> Follow {
            Follow(fork: files(fork), from: files(base), to: files(tag), folders: Self.folders)
        }

        @Test func `a file under a test target is the upstream's at the tag, also where the fork had changed or removed it`() {
            let follow = Self.follow(
                fork: ["Tests/BoxTests/A.swift": "1", "Tests/BoxTests/B.swift": "own", "Tests/BoxTests/Own.swift": "own"],
                from: ["Tests/BoxTests/A.swift": "1", "Tests/BoxTests/B.swift": "1", "Tests/BoxTests/C.swift": "1"],
                to: [
                    "Tests/BoxTests/A.swift": "2", "Tests/BoxTests/B.swift": "1", "Tests/BoxTests/C.swift": "1",
                    "Tests/BoxTests/Fixtures/new.json": "1",
                ]
            )
            #expect(
                follow.tree
                    == Self.files([
                        "Tests/BoxTests/A.swift": "2", "Tests/BoxTests/B.swift": "1", "Tests/BoxTests/C.swift": "1",
                        "Tests/BoxTests/Fixtures/new.json": "1", "Tests/BoxTests/Own.swift": "own",
                    ])
            )
            #expect(follow.lost == ["Tests/BoxTests/B.swift", "Tests/BoxTests/C.swift"])
        }

        @Test func `a file under Tests outside every target follows the upstream unless the fork removed it`() {
            let follow = Self.follow(
                fork: ["Tests/data.json": "own"],
                from: ["Tests/data.json": "1", "Tests/CMakeLists.txt": "1"],
                to: ["Tests/data.json": "2", "Tests/CMakeLists.txt": "2", "Tests/more.json": "1"]
            )
            #expect(follow.tree == Self.files(["Tests/data.json": "2", "Tests/more.json": "1"]))
            #expect(follow.kept == ["Tests/CMakeLists.txt"])
        }

        @Test func `a source file the fork replaced, added or removed stays the fork's, and is named where the upstream changed it`() {
            let follow = Self.follow(
                fork: ["Sources/Box/A.swift": "own", "Sources/Box/B.swift": "own", "Sources/Box/Own.swift": "own", "Sources/Box/D.swift": "own"],
                from: ["Sources/Box/A.swift": "1", "Sources/Box/B.swift": "1", "Sources/Box/C.swift": "1"],
                to: ["Sources/Box/A.swift": "2", "Sources/Box/B.swift": "1", "Sources/Box/C.swift": "2", "Sources/Box/D.swift": "1"]
            )
            #expect(follow.tree == Self.files(["Sources/Box/A.swift": "own", "Sources/Box/B.swift": "own", "Sources/Box/Own.swift": "own", "Sources/Box/D.swift": "own"]))
            #expect(follow.kept == ["Sources/Box/A.swift", "Sources/Box/C.swift", "Sources/Box/D.swift"])
        }

        @Test func `a source file that is new, and one the fork left unchanged, is the upstream's`() {
            let follow = Self.follow(
                fork: ["Sources/Box/A.swift": "1", "LICENSE-MIT": "own"],
                from: ["Sources/Box/A.swift": "1", "Sources/CBox/box.c": "1"],
                to: ["Sources/Box/A.swift": "2", "Sources/Box/New.swift": "1", "Sources/CBox/box.c": "1", "Sources/CBox/new.c": "1", "docs/new.md": "1"]
            )
            #expect(
                follow.tree == Self.files(["Sources/Box/A.swift": "2", "Sources/Box/New.swift": "1", "Sources/CBox/new.c": "1", "LICENSE-MIT": "own"])
            )
            #expect(follow.changed == ["Sources/Box/A.swift"])
            #expect(follow.new == ["Sources/Box/New.swift", "Sources/CBox/new.c"])
            #expect(follow.orphans == ["Sources/CBox/new.c"])
            #expect(follow.left == ["docs/new.md"])
        }

        @Test func `each file the upstream deleted is named with what becomes of it`() {
            let follow = Self.follow(
                fork: ["Sources/Box/A.swift": "1", "Sources/Box/B.swift": "own", "Tests/BoxTests/A.swift": "own"],
                from: ["Sources/Box/A.swift": "1", "Sources/Box/B.swift": "1", "Sources/Box/C.swift": "1", "Tests/BoxTests/A.swift": "1"],
                to: [:]
            )
            #expect(follow.tree == Self.files(["Sources/Box/B.swift": "own"]))
            #expect(
                follow.deletions == [
                    .init(path: "Sources/Box/A.swift", standing: .removed),
                    .init(path: "Sources/Box/B.swift", standing: .kept),
                    .init(path: "Sources/Box/C.swift", standing: .absent),
                    .init(path: "Tests/BoxTests/A.swift", standing: .removed),
                ]
            )
            let report = follow.report(renamed: ["Sources/Box/B.swift": "Sources/Box/E.swift"])
            #expect(report.contains { $0.contains("B.swift") && $0.hasSuffix("renamed it to Sources/Box/E.swift)") })
        }

        @Test func `no manifest of the root changes, whatever the upstream did to it`() {
            let follow = Self.follow(
                fork: ["Package.swift": "1", "Package@swift-6.0.swift": "1"],
                from: ["Package.swift": "1", "Package@swift-6.0.swift": "1"],
                to: ["Package.swift": "2", "Package@swift-6.4.swift": "1"]
            )
            #expect(follow.tree == Self.files(["Package.swift": "1", "Package@swift-6.0.swift": "1"]))
        }

        @Test func `the folders of targets are read from the path stated, else from where SwiftPM looks`() throws {
            let manifest = Package.Manifest.Evaluation(
                name: "box",
                toolsVersion: try #require(.init(parsing: "6.0")),
                targets: [
                    .init(name: "Box", kind: .regular),
                    .init(name: "CBox", kind: .regular, path: "./C/Box/"),
                    .init(name: "BoxTests", kind: .test),
                    .init(name: "MoreTests", kind: .test, path: "More"),
                    .init(name: "Root", kind: .regular, path: ".", sources: ["Root"]),
                ]
            )
            let folders = Follow.Folders(manifest, holding: ["Source/Box/A.swift", "Tests/BoxTests/A.swift", "Sources/Boxes/A.swift"])
            #expect(folders == .init(tests: ["Tests/BoxTests", "More"], sources: ["Source/Box", "C/Box", "Root"]))
        }

        @Test func `the manifest's changes name each part the upstream added, removed or changed`() throws {
            let old = Package.Manifest.Evaluation(
                name: "box",
                toolsVersion: try #require(.init(parsing: "6.0")),
                products: [.init(name: "Box", kind: .library(.automatic), targets: ["Box"])],
                targets: [.init(name: "Box", kind: .regular), .init(name: "Same", kind: .regular), .init(name: "Old", kind: .regular)],
                traits: [.init(name: "Fast")]
            )
            let new = Package.Manifest.Evaluation(
                name: "box",
                toolsVersion: try #require(.init(parsing: "6.2")),
                products: [.init(name: "Box", kind: .library(.automatic), targets: ["Box", "New"])],
                targets: [.init(name: "Box", kind: .regular, path: "Box"), .init(name: "Same", kind: .regular), .init(name: "New", kind: .regular)]
            )
            let changes = Follow.Manifest(from: old, to: new).changes
            #expect(changes.first?.hasPrefix("tools version") == true)
            #expect(changes.dropFirst() == ["product Box: changed", "trait Fast: removed", "target Box: changed", "target New: added", "target Old: removed"])
        }
    }
#endif
