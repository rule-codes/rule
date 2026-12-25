#if Command
    import Command
    import File_System
    import Rule
    import Rule_Counted
    import Testing

    import struct Swift.String

    @testable import Rule_Command

    @Test
    func `a counted suite is release-only and calls a counter's measure`() {
        let counted = """
            #if (os(macOS) || os(Linux)) && !DEBUG
                @Suite(.serialized)
                struct Performance {
                    static func count(_ body: () -> Void) -> UInt {
                        Linux.Memory.Allocation.Count.measure(body).calls.rawValue
                    }
                }
            #endif
            """
        #expect(Rule.Application.Allocations.isCountedSuite(counted))
        #expect(Rule.Application.Allocations.suite(in: counted) == "Performance")

        let counter = """
            #if canImport(Darwin)
                let measured = Darwin.Memory.Allocation.Count.measure {}
            #endif
            """
        #expect(!Rule.Application.Allocations.isCountedSuite(counter))
        #expect(!Rule.Application.Allocations.isCountedSuite("import Testing\n"))
    }

    @Test
    func `only passed tests are counted from swift-testing's output`() {
        let output = """
            Test "a digest makes no allocation" passed after 0.001 seconds.
            Test "hex makes one allocation" failed after 0.001 seconds.
            Suite Performance passed after 0.005 seconds.
            Test run with 2 tests in 1 suite passed after 0.005 seconds.
            """
        #expect(Rule.Application.Allocations.passed(in: output) == 1)
    }

    @Test
    func `allocations takes --check`() throws {
        let command = try Command.parse(Rule.Application.Allocations.self, from: ["--check"], initial: .init())
        #expect(command.check)
        #expect(!command.lines)
    }

    @Test
    func `--count takes the product a hand-written file imports, of a library with no call of its own`() {
        let manifest = """
            let package = Package(name: "kit", products: [.library(name: "Kit", targets: ["Kit"]), .library(name: "Kit Answers", targets: ["Kit Answers"])], targets: [.target(name: "Kit"), .target(name: "Kit Answers")])
            """
        let libraries = Rule::Rule.Counted.Manifest(manifest).libraries
        var countings = libraries.map {
            Rule.Application.Allocations.Counting(library: $0, plan: .init(values: [], calls: [], refusals: []), declared: 1, written: [])
        }
        countings[0].written = ["/kit/Tests/Allocations/Kit/Kit.run.swift"]
        countings[0].modules = ["Kit_Answers"]
        let source = Rule.Application.Allocations.Source(package: "kit", traits: [], support: [], checkout: "/work/kit")
        let placed = Rule.Application.Allocations.manifest(of: countings, source: source)
        #expect(placed.contains(".product(name: \"Kit Answers\", package: \"kit\")"))
        #expect(!placed.contains("Kit Answers Allocations"))
    }

    @Test
    func `--count excepts a package with no public call or only macros, and a hand-written call covers its declaration`() {
        let manifest = """
            let package = Package(name: "kit", products: [.library(name: "Kit", targets: ["Kit"])], targets: [.target(name: "Kit")])
            """
        guard let library = Rule::Rule.Counted.Manifest(manifest).libraries.first else {
            Issue.record("no library")
            return
        }
        let empty = Rule.Application.Allocations.Counting(library: library, plan: .init(values: [], calls: [], refusals: []), declared: 0, written: [])
        #expect(Rule.Application.Allocations.empty([empty]))
        #expect(!empty.live)

        let macro = """
            @freestanding(expression)
            public macro splat<each T>(_ value: repeat each T) -> (repeat each T) = #externalMacro(module: "M", type: "S")
            """
        let expanded = Rule::Rule.Counted.declarations(in: macro)
        let macroOnly = Rule.Application.Allocations.Counting(
            library: library,
            plan: Rule::Rule.Counted.plan(expanded),
            declared: expanded.count { $0.kind != .enumCase && !$0.stored },
            written: []
        )
        #expect(Rule.Application.Allocations.empty([macroOnly]))

        let source = """
            public enum Kit {
                public static func run(_ value: inout Int) -> Int { 0 }
                public static func mode(_ value: some Sendable) -> Int { 0 }
            }
            """
        let declarations = Rule::Rule.Counted.declarations(in: source)
        var counting = Rule.Application.Allocations.Counting(
            library: library,
            plan: Rule::Rule.Counted.plan(declarations),
            declared: declarations.count,
            written: ["/kit/Tests/Allocations/Kit/Kit.run.swift"]
        )
        #expect(!Rule.Application.Allocations.empty([counting]))
        #expect(counting.live)
        counting.counts = ["Kit.run(_:)": 0]
        counting.expected = ["Kit.run(_:)": 0]
        #expect(counting.results.map(\.call) == ["Kit.run(_:)"])
        #expect(counting.results.first?.byHand == true)
        #expect(counting.uncounted.map(\.declaration) == ["Kit.mode(_:)"])
        #expect(counting.uncounted.map(\.reason) == ["its call printed no count"])

        let listed = Rule::Rule.Counted.declarations(in: "public enum Kit { public static func size() -> Int { 0 } }")
        let unrun = Rule.Application.Allocations.Counting(library: library, plan: Rule::Rule.Counted.plan(listed), declared: 1, written: [])
        #expect(unrun.uncounted.map(\.reason) == ["its call printed no count"])

        var silent = Rule.Application.Allocations.Counting(library: library, plan: .init(values: [], calls: [], refusals: []), declared: 1, written: ["/kit/x.swift"])
        silent.byHand = ["Kit.size()"]
        #expect(silent.uncounted.map(\.reason) == ["its hand-written call printed no count"])
        silent.counts = ["Kit.size()": 0]
        #expect(silent.uncounted.isEmpty)
    }

    @Test
    func `--count --json prints one object per call and per declaration not counted`() {
        #expect(
            Rule.Application.Allocations.line(target: "Kit", call: "Kit.name()", count: 2, expected: 1, byHand: false)
                == #"{"target":"Kit","call":"Kit.name()","count":2,"expected":1,"verdict":"over","written":"generated"}"#
        )
        #expect(
            Rule.Application.Allocations.line(target: "Kit", declaration: "Kit.run(_:)", reason: "takes inout")
                == #"{"target":"Kit","declaration":"Kit.run(_:)","reason":"takes inout","cause":"count by hand"}"#
        )
    }

    @Test
    func `--count copies hand-written counted calls with their folders, beside the generated suite`() throws {
        let root = "/tmp/rule-allocations-copy-\(Swift.UInt.random(in: 0...Swift.UInt.max))"
        defer { Rule.Application.Sweep.remove(root) }
        let source = "\(root)/kit/Tests/Allocations/Kit"
        let target = "\(root)/scratch/Tests/Kit Allocations"
        try Rule.Application.Allocations.create("\(source)/Nested")
        try Rule.Application.Allocations.create(target)
        try Rule.Application.Rename.write("// top\n", to: Rule.Application.Compose.path("\(source)/Kit.run.swift"))
        try Rule.Application.Rename.write("// nested\n", to: Rule.Application.Compose.path("\(source)/Nested/Kit.run.swift"))
        try Rule.Application.Rename.write("// hand\n", to: Rule.Application.Compose.path("\(source)/Kit Allocations.swift"))
        try Rule.Application.Rename.write("// generated\n", to: Rule.Application.Compose.path("\(target)/Kit Allocations.swift"))

        let files = try Rule.Application.Allocations.swiftFiles(under: source)
        #expect(files.count == 3)
        try Rule.Application.Allocations.copy(files, from: source, into: target)

        #expect(try Rule.Application.Rename.text(at: Rule.Application.Compose.path("\(target)/Written/Written Kit.run.swift")) == "// top\n")
        #expect(try Rule.Application.Rename.text(at: Rule.Application.Compose.path("\(target)/Written/Nested/Written Nested Kit.run.swift")) == "// nested\n")
        #expect(try Rule.Application.Rename.text(at: Rule.Application.Compose.path("\(target)/Written/Written Kit Allocations.swift")) == "// hand\n")
        #expect(try Rule.Application.Rename.text(at: Rule.Application.Compose.path("\(target)/Kit Allocations.swift")) == "// generated\n")
    }

    @Test
    func `a scratch package is placed without the pins of an earlier run`() throws {
        let scratch = "/tmp/rule-allocations-pins-\(Swift.UInt.random(in: 0...Swift.UInt.max))"
        defer { Rule.Application.Sweep.remove(scratch) }
        try Rule.Application.Allocations.create(scratch)
        let pins = try Rule.Application.Compose.path("\(scratch)/Package.resolved")
        try Rule.Application.Rename.write("{}", to: pins)
        try Rule.Application.Allocations.place(
            [],
            source: .init(package: "kit", traits: [], support: [], checkout: nil),
            scratch: scratch
        )
        #expect(!File(pins).stat.isFile)
        #expect(File(try Rule.Application.Compose.path("\(scratch)/Tests")).stat.isDirectory)
    }

    @Test
    func `a package outside rule-codes is taken from the repository its origin names`() async throws {
        let root = "/tmp/rule-allocations-origin-\(Swift.UInt.random(in: 0...Swift.UInt.max))"
        defer { Rule.Application.Sweep.remove(root) }
        try Rule.Application.Allocations.create(root)
        for step in [["init"], ["remote", "add", "origin", "https://github.com/rule-forks/maker-kit"]] {
            let run = try await Rule.Application.Sweep.Lint.run(["git", "-C", root] + step)
            #expect(run.code == 0, "\(step): \(run.err)")
        }
        var source = Rule.Application.Allocations.Source(package: "kit", traits: [], support: [], checkout: nil)
        #expect(source.identity == "kit")
        source.location = try await Rule.Application.Allocations.location(of: root)
        #expect(source.identity == "maker-kit")
        try Rule.Application.Allocations.place([], source: source, scratch: "\(root)/scratch")
        let manifest = try Rule.Application.Rename.text(at: Rule.Application.Compose.path("\(root)/scratch/Package.swift"))
        #expect(manifest.contains(".package(url: \"https://github.com/rule-forks/maker-kit\", branch: \"main\")"))
        #expect(!manifest.contains("rule-codes/kit"))
    }
#endif
