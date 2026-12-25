#if Command
    import File_System
    import Rule
    import Rule_Composition
    import Testing

    @testable import Rule_Command

    @Suite struct `Rule.Application.Workspace Tests` {
        static let files: [(path: Swift.String, text: Swift.String)] = [
            (
                "shop.xcworkspace/workspace.json",
                """
                {
                  "groups": [
                    {"name": "fleet", "folders": ["fleet"], "isBeside": false, "members": [], "isLinked": false},
                    {"name": "shops", "folders": [], "isBeside": true, "members": ["till/till-app", "till/none"], "isLinked": false}
                  ],
                  "omitted": [{"path": "fleet/old", "why": "archived"}, {"path": "worn", "why": "archived"}],
                  "hosts": [{"project": "till/till-app/Till.xcodeproj", "name": "Till"}],
                  "executables": [{"package": "counter", "name": "count"}],
                  "uncompiled": [{"package": "prism", "target": "Prism Dark Tests", "trait": "Dark"}],
                  "run": "Debug"
                }

                """
            ),
            (
                "counter/Package.swift",
                """
                // swift-tools-version: 6.4
                import PackageDescription
                let package = Package(
                    name: "counter",
                    products: [.executable(name: "count", targets: ["Counter"])],
                    targets: [.executableTarget(name: "Counter")]
                )

                """
            ),
            (
                "derived/shop-abc/SourcePackages/checkouts/far/Package.swift",
                """
                // swift-tools-version: 6.4
                import PackageDescription
                let package = Package(
                    name: "far",
                    dependencies: [.package(url: "https://example.com/fleet/lens", branch: "main", traits: ["Deep"])],
                    targets: [.target(name: "Far")]
                )

                """
            ),
            (
                "derived/shop-abc/SourcePackages/workspace-state.json",
                """
                {"object": {"dependencies": [{"packageRef": {"identity": "far"}, "subpath": "far"}, {"packageRef": {"identity": "gone"}, "subpath": "gone"}]}, "version": 7}

                """
            ),
            (
                "fleet/lens/Checks/Edge/A.swift",
                """
                #if !Edge
                @Test func a() {}
                #else
                @Test func b() {}
                #endif

                """
            ),
            (
                "fleet/lens/Package.swift",
                """
                // swift-tools-version: 6.4
                import PackageDescription
                let package = Package(
                    name: "lens",
                    traits: [
                        .trait(name: "Macro"), .trait(name: "Frame", enabledTraits: ["Edge"]), .trait(name: "Edge"), .trait(name: "Deep"), .trait(name: "Wide"),
                    ],
                    targets: [
                        .target(name: "Lens"), .testTarget(name: "Lens Tests"), .testTarget(name: "Lens Macro Tests"),
                        .testTarget(name: "Lens Edge Tests", path: "Checks/Edge"), .testTarget(name: "Lens Deep Tests"), .testTarget(name: "Lens Wide Tests"),
                    ]
                )

                """
            ),
            (
                "fleet/lens/Tests/Lens Deep Tests/A.swift",
                """
                #if Deep
                @Test func a() {}
                #endif

                """
            ),
            (
                "fleet/lens/Tests/Lens Macro Tests/A.swift",
                """
                #if os(macOS) && Macro
                @Test func a() {}
                #elseif Macro || Wide
                @Test func b() {}
                #endif

                """
            ),
            (
                "fleet/lens/Tests/Lens Tests/A.swift",
                """
                #if Macro
                @Test func a() {}
                #endif
                @Test func b() {}

                """
            ),
            (
                "fleet/lens/Tests/Lens Wide Tests/A.swift",
                """
                #if (Wide)
                final class Wide { func testA() {} }
                #endif

                """
            ),
            (
                "fleet/old/Package.swift",
                """
                // swift-tools-version: 6.4
                import PackageDescription
                let package = Package(
                    name: "old",
                    targets: [.target(name: "Old")]
                )

                """
            ),
            (
                "fleet/stands/prism/Package.swift",
                """
                // swift-tools-version: 6.4
                import PackageDescription
                let package = Package(
                    name: "prism",
                    traits: [.default(enabledTraits: ["Color"]), .trait(name: "Color"), .trait(name: "Dark")],
                    dependencies: [
                        .package(url: "https://example.com/fleet/lens", branch: "main", traits: [
                            .trait(name: "Frame", condition: .when(traits: ["Color"])), .trait(name: "Wide", condition: .when(traits: ["Dark"])),
                        ])
                    ],
                    targets: [.target(name: "Prism"), .testTarget(name: "Prism Tests"), .testTarget(name: "Prism Dark Tests")]
                )

                """
            ),
            (
                "fleet/stands/prism/Tests/Prism Dark Tests/A.swift",
                """
                @Test func a() {}

                """
            ),
            (
                "fleet/stands/prism/Tests/Prism Tests/A.swift",
                """
                @Test func a() {}

                """
            ),
            (
                "till/till-app/Package.swift",
                """
                // swift-tools-version: 6.4
                import PackageDescription
                let package = Package(
                    name: "till-app",
                    targets: [.target(name: "Till")]
                )

                """
            ),
            (
                "till/till-app/Till.xcodeproj/xcshareddata/xcschemes/Till.xcscheme",
                """
                <BuildableReference BlueprintIdentifier = "0123456789ABCDEF01234567">

                """
            ),
            (
                "worn/Package.swift",
                """
                // swift-tools-version: 6.4
                import PackageDescription
                let package = Package(
                    name: "old",
                    targets: [.target(name: "Old")]
                )

                """
            ),
        ]

        static func fixture() throws -> Swift.String {
            let root = "/tmp/rule-workspace-\(Swift.UInt.random(in: 0...Swift.UInt.max))"
            for repository in ["fleet/lens", "fleet/stands/prism", "fleet/old", "worn", "counter", "notes"] {
                try Rule.Application.Compose.make("\(root)/\(repository)/.git")
            }
            for (path, text) in files {
                let folder = path.split(separator: "/").dropLast().joined(separator: "/")
                try Rule.Application.Compose.make("\(root)/\(folder)")
                try Rule.Application.Compose.write(text, at: "\(root)/\(path)")
            }
            return "\(try Rule.Application.Rename.resolved(root))"
        }

        static func text(_ file: Swift.String) throws -> Swift.String {
            try Rule.Composition.text(at: try Rule.Application.Compose.path(file))
        }

        @Test func `the members and the scheme are those of the script it replaces, and a second run writes nothing`() async throws {
            let root = try Self.fixture()
            let command = Rule.Application.Workspace(workspace: "\(root)/shop.xcworkspace", derived: "\(root)/derived")
            let folder = "\(root)/shop.xcworkspace"
            let files = ["\(folder)/contents.xcworkspacedata", "\(folder)/xcshareddata/xcschemes/shop.xcscheme"]
            #expect(try await command.written() == .init(members: 5, builds: 6, tests: 4, files: files))
            #expect(try Self.text(files[0]) == Self.contents)
            #expect(try Self.text(files[1]) == Self.scheme)
            #expect(try await command.written().files.isEmpty)
        }

        @Test func `named members alone stand in the last group, and without a resolution only their own asks count`() async throws {
            let root = try Self.fixture()
            let into = "\(root)/out.xcworkspace"
            let command = Rule.Application.Workspace(
                workspace: "\(root)/shop.xcworkspace",
                only: ["fleet/lens"],
                derived: "\(root)/none",
                into: into
            )
            let outcome = try await command.written()
            #expect(outcome.members == 2)
            #expect(outcome.tests == 2)
            #expect(outcome.notes.count == 1)
            #expect(try Self.text("\(into)/contents.xcworkspacedata").contains("name = \"shops\">\n      <FileRef\n         location = \"group:fleet/lens\">"))
            #expect(!File.System.Stat.exists(at: try Rule.Application.Compose.path("\(root)/shop.xcworkspace/contents.xcworkspacedata")))
        }

        @Test func `a resolved original asks for nothing where the workspace holds a fork of the same name`() async throws {
            func manifest(_ dependencies: Swift.String) -> Swift.String {
                "// swift-tools-version: 6.4\nimport PackageDescription\n"
                    + "let package = Package(name: \"swift-nio\", dependencies: [\(dependencies)], targets: [.target(name: \"NIO\")])\n"
            }
            func tests(fork: Swift.String) async throws -> Swift.Int {
                let root = try Self.fixture()
                let packages = "\(root)/derived/shop-abc/SourcePackages"
                try Rule.Application.Compose.make("\(root)/fleet/\(fork)/.git")
                try Rule.Application.Compose.write(manifest(""), at: "\(root)/fleet/\(fork)/Package.swift")
                try Rule.Application.Compose.make("\(packages)/checkouts/swift-nio")
                try Rule.Application.Compose.write(
                    manifest(".package(url: \"https://example.com/fleet/lens\", branch: \"main\", traits: [\"Macro\"])"),
                    at: "\(packages)/checkouts/swift-nio/Package.swift"
                )
                try Rule.Application.Compose.write(
                    #"{"object": {"dependencies": [{"subpath": "far"}, {"subpath": "swift-nio"}]}, "version": 7}"#,
                    at: "\(packages)/workspace-state.json"
                )
                return try await Rule.Application.Workspace(workspace: "\(root)/shop.xcworkspace", derived: "\(root)/derived").written().tests
            }
            #expect(try await tests(fork: "apple-swift-nio") == 5)
            #expect(try await tests(fork: "swift-nio") == 4)
        }

        static let contents = """
            <?xml version="1.0" encoding="UTF-8"?>
            <Workspace
               version = "1.0">
               <Group
                  location = "container:"
                  name = "fleet">
                  <FileRef
                     location = "group:fleet/lens">
                  </FileRef>
                  <FileRef
                     location = "group:fleet/stands/prism">
                  </FileRef>
               </Group>
               <Group
                  location = "container:"
                  name = "shops">
                  <FileRef
                     location = "group:counter">
                  </FileRef>
                  <FileRef
                     location = "group:till/till-app">
                  </FileRef>
               </Group>
               <Group
                  location = "container:"
                  name = "Hosts">
                  <FileRef
                     location = "group:till/till-app/Till.xcodeproj">
                  </FileRef>
               </Group>
            </Workspace>

            """

        static let scheme = """
            <?xml version="1.0" encoding="UTF-8"?>
            <Scheme
               LastUpgradeVersion = "2710"
               version = "1.3">
               <BuildAction
                  parallelizeBuildables = "YES"
                  buildImplicitDependencies = "YES">
                  <BuildActionEntries>
                     <BuildActionEntry
                        buildForTesting = "YES"
                        buildForRunning = "YES"
                        buildForProfiling = "NO"
                        buildForArchiving = "NO"
                        buildForAnalyzing = "YES">
                           <BuildableReference
                              BuildableIdentifier = "primary"
                              BlueprintIdentifier = "Lens"
                              BuildableName = "Lens"
                              BlueprintName = "Lens"
                              ReferencedContainer = "container:fleet/lens">
                           </BuildableReference>
                     </BuildActionEntry>
                     <BuildActionEntry
                        buildForTesting = "YES"
                        buildForRunning = "YES"
                        buildForProfiling = "NO"
                        buildForArchiving = "NO"
                        buildForAnalyzing = "YES">
                           <BuildableReference
                              BuildableIdentifier = "primary"
                              BlueprintIdentifier = "Prism"
                              BuildableName = "Prism"
                              BlueprintName = "Prism"
                              ReferencedContainer = "container:fleet/stands/prism">
                           </BuildableReference>
                     </BuildActionEntry>
                     <BuildActionEntry
                        buildForTesting = "YES"
                        buildForRunning = "YES"
                        buildForProfiling = "NO"
                        buildForArchiving = "NO"
                        buildForAnalyzing = "YES">
                           <BuildableReference
                              BuildableIdentifier = "primary"
                              BlueprintIdentifier = "Counter"
                              BuildableName = "Counter"
                              BlueprintName = "Counter"
                              ReferencedContainer = "container:counter">
                           </BuildableReference>
                     </BuildActionEntry>
                     <BuildActionEntry
                        buildForTesting = "YES"
                        buildForRunning = "YES"
                        buildForProfiling = "NO"
                        buildForArchiving = "NO"
                        buildForAnalyzing = "YES">
                           <BuildableReference
                              BuildableIdentifier = "primary"
                              BlueprintIdentifier = "Till"
                              BuildableName = "Till"
                              BlueprintName = "Till"
                              ReferencedContainer = "container:till/till-app">
                           </BuildableReference>
                     </BuildActionEntry>
                     <BuildActionEntry
                        buildForTesting = "YES"
                        buildForRunning = "YES"
                        buildForProfiling = "NO"
                        buildForArchiving = "NO"
                        buildForAnalyzing = "YES">
                           <BuildableReference
                              BuildableIdentifier = "primary"
                              BlueprintIdentifier = "count"
                              BuildableName = "count"
                              BlueprintName = "count"
                              ReferencedContainer = "container:counter">
                           </BuildableReference>
                     </BuildActionEntry>
                     <BuildActionEntry
                        buildForTesting = "YES"
                        buildForRunning = "YES"
                        buildForProfiling = "NO"
                        buildForArchiving = "NO"
                        buildForAnalyzing = "YES">
                           <BuildableReference
                              BuildableIdentifier = "primary"
                              BlueprintIdentifier = "0123456789ABCDEF01234567"
                              BuildableName = "Till.app"
                              BlueprintName = "Till"
                              ReferencedContainer = "container:till/till-app/Till.xcodeproj">
                           </BuildableReference>
                     </BuildActionEntry>
                  </BuildActionEntries>
               </BuildAction>
               <TestAction
                  buildConfiguration = "Debug"
                  selectedDebuggerIdentifier = ""
                  selectedLauncherIdentifier = "Xcode.IDEFoundation.Launcher.PosixSpawn"
                  shouldUseLaunchSchemeArgsEnv = "NO">
                  <Testables>
                     <TestableReference
                        skipped = "NO"
                        parallelizable = "NO">
                        <BuildableReference
                           BuildableIdentifier = "primary"
                           BlueprintIdentifier = "Lens Tests"
                           BuildableName = "Lens Tests"
                           BlueprintName = "Lens Tests"
                           ReferencedContainer = "container:fleet/lens">
                        </BuildableReference>
                     </TestableReference>
                     <TestableReference
                        skipped = "NO"
                        parallelizable = "NO">
                        <BuildableReference
                           BuildableIdentifier = "primary"
                           BlueprintIdentifier = "Lens Edge Tests"
                           BuildableName = "Lens Edge Tests"
                           BlueprintName = "Lens Edge Tests"
                           ReferencedContainer = "container:fleet/lens">
                        </BuildableReference>
                     </TestableReference>
                     <TestableReference
                        skipped = "NO"
                        parallelizable = "NO">
                        <BuildableReference
                           BuildableIdentifier = "primary"
                           BlueprintIdentifier = "Lens Deep Tests"
                           BuildableName = "Lens Deep Tests"
                           BlueprintName = "Lens Deep Tests"
                           ReferencedContainer = "container:fleet/lens">
                        </BuildableReference>
                     </TestableReference>
                     <TestableReference
                        skipped = "NO"
                        parallelizable = "NO">
                        <BuildableReference
                           BuildableIdentifier = "primary"
                           BlueprintIdentifier = "Prism Tests"
                           BuildableName = "Prism Tests"
                           BlueprintName = "Prism Tests"
                           ReferencedContainer = "container:fleet/stands/prism">
                        </BuildableReference>
                     </TestableReference>
                  </Testables>
               </TestAction>
               <LaunchAction
                  buildConfiguration = "Debug"
                  selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
                  selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
                  launchStyle = "0"
                  useCustomWorkingDirectory = "NO"
                  ignoresPersistentStateOnLaunch = "NO"
                  debugDocumentVersioning = "YES"
                  debugServiceExtension = "internal"
                  allowLocationSimulation = "YES">
               </LaunchAction>
               <ProfileAction
                  buildConfiguration = "Release"
                  shouldUseLaunchSchemeArgsEnv = "YES"
                  savedToolIdentifier = ""
                  useCustomWorkingDirectory = "NO"
                  debugDocumentVersioning = "YES">
               </ProfileAction>
               <AnalyzeAction
                  buildConfiguration = "Debug">
               </AnalyzeAction>
               <ArchiveAction
                  buildConfiguration = "Release"
                  revealArchiveInOrganizer = "YES">
               </ArchiveAction>
            </Scheme>

            """
    }
#endif
