#if Command
    import File_System
    import Rule
    import Rule_Composition
    import Rule_Sweep
    import Testing

    @testable import Rule_Command

    @Suite struct `Rule.Application.Sweep.Measuring Tests` {
        @Test func `every prefix of a check names files of the rule that was built`() {
            let listing = Rule.Application.Version.listing
            guard !listing.isEmpty else { return }
            for method in Rule.Sweep.Method.allCases {
                for prefix in method.prefixes { #expect(listing.contains("\t\(prefix)"), "\(method): \(prefix)") }
            }
        }

        @Test func `a nested test package and the packages from outside are read, and resolved to their revisions`() async throws {
            let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-measuring-tests", key: "", suffix: "")
            let fleet = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-measuring-"))"
            defer { Rule.Application.Sweep.remove(fleet) }
            let manifests = [
                "app/Package.swift": #".package(url: "https://github.com/rule-codes/core.git", branch: "main"),"#,
                "app/Tests/Package.swift": #".package(url: "https://github.com/rule-codes/bench", branch: "main"), .package(url: "https://github.com/swiftlang/Swift-Syntax.git", from: "1.0.0"),"#,
                "core/Package.swift": #"// "https://swift.org/a/b""#,
                "bench/Package.swift": "",
                "checkouts/Swift-Syntax/Package.swift": #".package(url: "https://github.com/apple/deep", from: "1.0.0"), .package(url: "https://github.com/apple/unused", from: "1.0.0")"#,
            ]
            for (file, text) in manifests {
                try Rule.Application.Compose.make("\(fleet)/\(file.dropLast("/Package.swift".count))")
                try Rule.Application.Compose.write(text, at: "\(fleet)/\(file)")
            }
            try Rule.Application.Compose.write(
                #"""
                {"pins":[{"identity":"swift-syntax","location":"https://github.com/swiftlang/Swift-Syntax.git","state":{"revision":"000000000000000000000000000000000000000a"}},
                {"identity":"deep","location":"https://github.com/apple/deep","state":{"revision":"000000000000000000000000000000000000000b"}},
                {"identity":"beside","location":"https://github.com/apple/beside","state":{"revision":"000000000000000000000000000000000000000c"}}]}
                """#,
                at: "\(fleet)/app/Package.resolved"
            )
            let nodes = try await Rule.Application.Sweep.Graph.nodes(fleet: fleet, heads: ["app": .init(sha: "1"), "core": .init(sha: "2"), "bench": .init(sha: "3")], inventory: .init(rows: []))
            let app = nodes.first { $0.name == "app" }
            #expect(app?.dependencies == ["core"])
            #expect(app?.nested == ["bench"])
            #expect(app?.outside == ["swiftlang/swift-syntax"])
            let resolved = Rule.Application.Sweep.Measuring.resolved(app?.outside ?? [], roots: ["\(fleet)/app"], checkouts: "\(fleet)/checkouts")
            #expect(resolved == ["swiftlang/swift-syntax": "000000000000000000000000000000000000000a", "apple/deep": "000000000000000000000000000000000000000b"])
            #expect(Rule.Application.Sweep.Measuring.resolved(["apple/none"], roots: ["\(fleet)/app"], checkouts: fleet) == ["apple/none": "unresolved"])
        }
    }
#endif
