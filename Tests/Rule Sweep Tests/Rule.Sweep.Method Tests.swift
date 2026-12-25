#if Command
    import Rule
    import Testing

    @testable import Rule_Composition
    @testable import Rule_Sweep

    @Suite struct `Rule.Sweep.Method Tests` {
        static let files = [
            "Sources/Rule Command/Rule.Application.Sweep.Part.Run.swift", "Sources/Rule Command/Rule.Application.Sweep.Package.Run.swift",
            "Sources/Rule Command/Rule.Application.Allocations.swift", "Sources/Rule Command/Rule.Application.Hops.swift",
            "Sources/Rule Command/Rule.Application.Hidden.swift", "Sources/Rule Command/Rule.CI.Command.swift",
            "Sources/Rule Composition/Rule.Composition.Log.swift", "Sources/Rule Composition/Rule.Composition.Workspace.swift",
            "Sources/Rule Sweep/Rule.Sweep.Proof.swift", "Sources/Rule Linter Rule Byte/Lint.Byte.swift",
            "Sources/Rule Command/Rule.Application.Secrets.swift", "Sources/Rule Sweep/Rule.Sweep.Method.revision.swift",
            "Sources/Rule Command/Rule.Application.Sweep.Reports.swift", "Sources/Rule Readme/Rule.Readme.swift",
            "Sources/Rule Command/Rule.Application.Coverage.swift", "Sources/Rule Conformance/Rule.Conformance.Probe.swift",
            "Sources/Rule Laws/Rule.Laws.swift",
        ]

        static func moved(by file: Swift.String) -> [Rule.Sweep.Method] {
            func listing(_ changed: Swift.String?) -> Swift.String {
                files.map { "100644 blob \($0 == changed ? "b" : "a")\t\($0)\n" }.joined()
            }
            return Rule.Sweep.Method.allCases.filter { $0.version(listing: listing(nil)) != $0.version(listing: listing(file)) }
        }

        @Test(
            arguments: [
                (files[0], [Rule.Sweep.Method]()), (files[1], []), (files[2], [.allocations, .hops, .hidden, .coverage, .conformances, .laws]), (files[3], [.hops]),
                (files[4], [.hidden]), (files[5], [.validate]), (files[6], []), (files[7], []), (files[8], []), (files[9], []),
                (files[10], [.hidden]), (files[11], []),
                (files[12], [.interface, .readme, .coverage, .conformances, .laws]), (files[13], [.readme]), (files[14], [.hidden, .coverage, .laws]),
                (files[15], [.conformances]), (files[16], [.readme, .laws]),
            ]
        )
        func `a file of rule moves the version of the checks it decides, and of no other`(_ file: Swift.String, _ methods: [Rule.Sweep.Method]) {
            #expect(Self.moved(by: file) == methods)
        }

        @Test func `a check's version holds its own revision and no other check's`() {
            for method in [Rule.Sweep.Method.tests, .package] {
                let title = "rule \(method.rawValue) \(method.revision)"
                #expect(method.version(listing: "") == "\(method.rawValue):\(Rule.Sweep.Lint.Identity.digest(listing: "", title: title) { _ in true })")
            }
        }

        @Test func `a subject is its content, all that is beneath it, and the packages from outside that any of it names`() {
            let nodes: [Rule.Composition.Plan.Node] = [
                .init(name: "app", kind: nil, files: 1, dependencies: ["core"], content: "a", nested: ["bench"], outside: []),
                .init(name: "core", kind: nil, files: 1, dependencies: ["base"], content: "c", nested: ["app"], outside: ["swiftlang/swift-syntax"]),
                .init(name: "base", kind: nil, files: 1, dependencies: ["core"], content: "b"),
                .init(name: "bench", kind: nil, files: 1, dependencies: [], content: "d", outside: ["apple/swift-nio"]),
                .init(name: "beside", kind: nil, files: 1, dependencies: ["app"], content: "e", outside: ["apple/swift-log"]),
            ]
            let graph = Swift.Dictionary(nodes.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
            let subject = Rule.Sweep.Subject("app", in: graph)
            #expect(subject?.content == "a")
            #expect(subject?.beneath == ["core": "c", "base": "b", "bench": "d"])
            #expect(subject?.outside == ["apple/swift-nio", "swiftlang/swift-syntax"])
            #expect(Rule.Sweep.Subject("missing", in: graph) == nil)
        }
    }
#endif
