#if Command
    import File_System
    import JSON
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Fork.Surface {
        @Suite struct Test {
            #if os(macOS)
                @Test(.timeLimit(.minutes(10)))
                func `what the original obsoletes at the fork's version of macOS is not missing, and what it still offers there is`() async throws {
                    typealias Repository = Rule.Application.Fork.Oracle.Test
                    let anchor = try File.Path.Temporary.deterministic(prefix: "rule-fork-surface-tests", key: "", suffix: "")
                    let root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-fork-surface-version-"))
                    defer { try? root.delete.recursive() }
                    let (upstream, checkout) = ("\(root.path)/upstream", "\(root.path)/fork")
                    let old = "@available(macOS, obsoleted: 14) public struct Old { public var value = 1 }\n"
                    for (side, version, source) in [(upstream, "v12", old + "public struct Lost {}\n"), (checkout, "v15", old)] {
                        try Rule.Application.Compose.make("\(side)/Sources/M")
                        try Rule.Application.Compose.write(
                            "// swift-tools-version: 6.0\nimport PackageDescription\nlet package = Package(name: \"m\", platforms: [.macOS(.\(version))], "
                                + "products: [.library(name: \"M\", targets: [\"M\"])], targets: [.target(name: \"M\")])\n",
                            at: "\(side)/Package.swift"
                        )
                        try Rule.Application.Compose.write(source, at: "\(side)/Sources/M/M.swift")
                        for arguments in Repository.commits { try Repository.git(arguments, at: side) }
                    }
                    let inventory = try Rule.Application.Fork.Pins.Test.stated(upstream, of: checkout, in: "\(root.path)")
                    let checked = try await Rule.Application.Fork.Surface(work: "\(root.path)/work", inventory: inventory).check(checkout)
                    let gaps = try checked.lines.split(separator: "\n").map { try JSON.parse(Swift.String($0)) }
                    #expect(checked.failed)
                    #expect(gaps.map { Swift.String($0["symbol"]) } == ["Lost"])
                    #expect(gaps.map { Swift.String($0["kind"]) } == ["missing"])
                }
            #endif

            @Test
            func `the module map of a C target at the package's root is found`() throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-fork-surface-tests", key: "", suffix: "")
                let root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-fork-surface-root-"))
                defer { try? root.delete.recursive() }
                let include = "\(root.path)/CRoot/include"
                try Rule.Application.Compose.make(include)
                try Rule.Application.Compose.write("module CRoot {}\n", at: "\(include)/module.modulemap")

                let arguments = Rule.Application.Fork.Surface.clang(of: "\(root.path)", build: "\(root.path)/.build", targets: [:])
                #expect(arguments.contains("-fmodule-map-file=\(include)/module.modulemap"))
                #expect(arguments.contains("-I\(include)"))
            }

            @Test
            func `the module maps of a package are those of its C targets and of its system libraries`() throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-fork-surface-tests", key: "", suffix: "")
                let root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-fork-surface-tests-"))
                defer { try? root.delete.recursive() }
                let sources = "\(root.path)/Sources"
                for directory in ["CTarget/include", "_CSystem", "Library"] {
                    try Rule.Application.Compose.make("\(sources)/\(directory)")
                }
                for file in ["CTarget/include/module.modulemap", "_CSystem/module.modulemap", "Library/Library.swift"] {
                    try Rule.Application.Compose.write("", at: "\(sources)/\(file)")
                }

                let arguments = Rule.Application.Fork.Surface.clang(of: "\(root.path)", build: "\(root.path)/.build", targets: [:])

                #expect(
                    arguments == [
                        "-Xcc", "-fmodule-map-file=\(sources)/CTarget/include/module.modulemap",
                        "-Xcc", "-fmodule-map-file=\(sources)/_CSystem/module.modulemap",
                        "-Xcc", "-I\(sources)/CTarget/include",
                        "-Xcc", "-I\(sources)/_CSystem",
                    ]
                )
            }

            @Test
            func `the module map of a target that the manifest leaves out on this platform is not read`() throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-fork-surface-tests", key: "", suffix: "")
                let root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-fork-surface-platform-"))
                defer { try? root.delete.recursive() }
                let package = "\(root.path)"
                let dependency = "\(package)/.build/checkouts/dependency"
                for include in ["\(package)/Sources/GRDBSQLite", "\(package)/Sources/SQLite3", "\(dependency)/Sources/CTarget"] {
                    try Rule.Application.Compose.make("\(include)/include")
                    try Rule.Application.Compose.write("", at: "\(include)/include/module.modulemap")
                }
                let described = #"{"targets": [{"name": "GRDBSQLite", "path": "Sources/GRDBSQLite"}, {"name": "GRDB", "path": "GRDB"}]}"#
                let paths = try #require(Rule.Application.Fork.Surface.paths(described: described))

                let arguments = Rule.Application.Fork.Surface.clang(of: package, build: "\(package)/.build", targets: [package: paths])

                #expect(
                    arguments == [
                        "-Xcc", "-fmodule-map-file=\(package)/Sources/GRDBSQLite/include/module.modulemap",
                        "-Xcc", "-fmodule-map-file=\(dependency)/Sources/CTarget/include/module.modulemap",
                        "-Xcc", "-I\(package)/Sources/GRDBSQLite/include",
                        "-Xcc", "-I\(dependency)/Sources/CTarget/include",
                    ]
                )
            }
        }
    }
#endif
