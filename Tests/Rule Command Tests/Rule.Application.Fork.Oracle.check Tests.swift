#if Command
    import File_System
    import JSON
    import Rule
    import Rule_Fork
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Fork.Oracle {
        @Suite(.serialized, .timeLimit(.minutes(10))) struct Check {
            @Test
            func `a test that fails beside another one is a gap where the original's never does, and none where it fails there too`() async throws {
                let tests = ["M.Tests/S.swift": Self.racing]
                let fork = try await Self.check(original: "false", fork: "true", tests: tests)
                #expect(fork.failed)
                #expect(fork.gaps.map(\.symbol) == ["M_Tests.S.second()"])
                let both = try await Self.check(original: "true", fork: "true", tests: tests)
                #expect(!both.failed)
                #expect(both.gaps.isEmpty)
            }

            @Test
            func `two tests that disturb each other as processes are no gap, and a pair that only the fork fails under load stays a gap`() async throws {
                for (check, isShared) in [("true", true), ("M.shared", false)] {
                    let folder = "/tmp/rule-fork-disturbing-\(Swift.Int.random(in: 0..<1_000_000_000))"
                    defer { Rule.Application.Sweep.remove(folder) }
                    try Rule.Application.Compose.make(folder)
                    let source = Self.disturbing.replacing("FOLDER", with: folder).replacing("CHECK", with: check)
                    let found = try await Self.check(original: "false", fork: "true", tests: ["M.Tests/D.swift": source])
                    #expect(found.failed != isShared)
                    #expect(Swift.Set(found.gaps.map(\.symbol)) == (isShared ? [] : ["M_Tests.first()", "M_Tests.second()"]))
                }
            }

            @Test
            func `a test file that does not compile in the original either is taken from the fork, and one that compiles there is a gap`() async throws {
                let broken = "import Testing\n@Test func old() { let one: Int = \"1\" }\n"
                let mended = "import Testing\n@Test func old() { #expect(1 == 1) }\n"
                let ours = "import Testing\nimport M\n@Test func value() { #expect(M.shared) }\n"
                let theirs = "import Testing\nimport M\n@Test func value() { #expect(M.shared); #expect(M.only) }\n"
                let found = try await Self.check(
                    original: "true; public static let only = true",
                    fork: "true",
                    tests: ["M.Tests/Old.swift": broken, "M.Tests/New.swift": theirs],
                    replaced: ["M.Tests/Old.swift": mended, "M.Tests/New.swift": ours]
                )
                #expect(found.failed)
                #expect(Swift.Set(found.gaps.map(\.file)) == ["Tests/M.Tests/New.swift"])
                #expect(found.gaps.allSatisfy { $0.kind == "compile" })
            }

            @Test
            func `an original that does not compile is seen without census, the fork's own tests run, and its checkout stays whole`() async throws {
                let found = try await Self.check(
                    original: "nothing",
                    fork: "true",
                    tests: ["M.Tests/A.swift": "import Testing\nimport M\n@Test func value() { #expect(!M.shared) }\n"],
                    replaced: [
                        "M.Tests/A.swift": "import Testing\nimport M\n@Test func value() { #expect(M.shared) }\n",
                        "M.Tests/B.swift": "import Testing\n@Test func other() { let one: Int = \"1\" }\n",
                    ]
                )
                #expect(Swift.Set(found.gaps.map(\.file)) == ["Tests/M.Tests/B.swift"])
                #expect(found.isWhole)
            }

            #if !os(Windows)
                @Test
                func `a Swift Testing test that never ends is named by the gap of the run`() async throws {
                    let found = try await Self.check(original: "false", fork: "true", tests: ["M.Tests/H.swift": Self.endless], silence: 20)
                    #expect(found.failed)
                    #expect(found.gaps.map(\.kind) == ["run"])
                    #expect(found.gaps.allSatisfy { $0.message.contains("time limit") && $0.message.contains("endless()") })
                }

                @Test
                func `an XCTest test that never ends is named by the gap of the run`() async throws {
                    let found = try await Self.check(original: "false", fork: "true", tests: ["M.Tests/X.swift": Self.stuck], silence: 20)
                    #expect(found.failed)
                    #expect(found.gaps.map(\.kind) == ["run"])
                    #expect(found.gaps.allSatisfy { $0.message.contains("time limit") && $0.message.contains("X/testStuck") })
                }

                @Test
                func `tests that hang only beside each other are no gap where the original's do too, and one where they do not`() async throws {
                    let tests = ["M.Tests/B.swift": Self.meeting, "N.Tests/N.swift": "import Testing\n@Test func other() {}\n"]
                    let both = try await Self.check(original: "true", fork: "true", tests: tests, silence: 20)
                    #expect(!both.failed)
                    #expect(both.gaps.isEmpty)
                    let fork = try await Self.check(original: "false", fork: "true", tests: tests, silence: 20)
                    #expect(fork.failed)
                    #expect(fork.gaps.map(\.kind) == ["run"])
                    #expect(fork.gaps.allSatisfy { $0.message.contains("beside each other") && $0.message.contains("first()") })
                }
            #endif

            @Test
            func `with several test targets a test that hangs alone beside others that hang only together stays a gap`() async throws {
                let tests = ["M.Tests/B.swift": Self.meeting, "N.Tests/H.swift": Self.endless]
                let found = try await Self.check(original: "false", fork: "true", tests: tests, silence: 15)
                #expect(found.failed)
                #expect(found.gaps.contains { $0.message.contains("time limit") && $0.message.contains("endless()") })
            }

            #if os(Linux)
                @Test
                func `a spread of times alone runs again alone and must pass, and one beside another error or that never passes is a gap`() async throws {
                    let counter = "/tmp/rule-fork-spread-\(Swift.Int.random(in: 0..<1_000_000_000))"
                    defer { Rule.Application.Sweep.remove(counter) }
                    let found = try await Self.check(
                        original: "false",
                        fork: "true",
                        tests: ["M.Tests/P.swift": Self.spreading.replacing("COUNTER", with: counter)]
                    )
                    #expect(found.failed)
                    #expect(Swift.Set(found.gaps.map(\.symbol)) == ["M_Tests.P.testBoth", "M_Tests.P.testNever"])
                }
            #endif

            @Test
            func `what differs between two test files is shown line by line`() async throws {
                let root = "/tmp/rule-fork-difference-\(Swift.Int.random(in: 0..<1_000_000_000))"
                defer { Rule.Application.Sweep.remove(root) }
                for (side, value) in [("a", 1), ("b", 2)] {
                    try Rule.Application.Compose.make("\(root)/\(side)/Tests")
                    try Rule.Application.Compose.write("first\n#expect(x == \(value))\n", at: "\(root)/\(side)/Tests/A.swift")
                }
                let lines = try await Rule.Application.Fork.Oracle.difference(of: "Tests/A.swift", from: "\(root)/a", to: "\(root)/b")
                #expect(lines.contains("-#expect(x == 1)"))
                #expect(lines.contains("+#expect(x == 2)"))
                #expect(try await Rule.Application.Fork.Oracle.difference(of: "Tests/A.swift", from: "\(root)/a", to: "\(root)/a").isEmpty)
            }

            static let spreading = """
                import Foundation
                import M
                import XCTest

                final class P: XCTestCase {
                    func spread() {
                        let said = "failed: The relative standard deviation of the measurements is 10.185% which is higher than the max allowed of 10.000%."
                        recordFailure(withDescription: said, inFile: #file, atLine: #line, expected: true)
                    }

                    func testOnce() {
                        guard M.shared else { return }
                        let runs = ((try? String(contentsOfFile: "COUNTER", encoding: .utf8)) ?? "") + "."
                        try? runs.write(toFile: "COUNTER", atomically: true, encoding: .utf8)
                        if runs.count < 3 { spread() }
                    }

                    func testBoth() {
                        guard M.shared else { return }
                        spread()
                        XCTAssertEqual(1, 2)
                    }

                    func testNever() {
                        if M.shared { spread() }
                    }
                }

                """

            static let endless = """
                import Testing

                @Test func endless() async throws { try await Task.sleep(nanoseconds: 100_000_000_000_000) }

                """

            static let stuck = """
                import Foundation
                import XCTest

                final class X: XCTestCase {
                    func testStuck() { while true { sleep(100) } }
                }

                """

            static let meeting = """
                import Testing
                import M

                actor Present {
                    var count = 0
                    func add(_ more: Int) -> Int {
                        count += more
                        return count
                    }
                }

                let present = Present()

                func meet() async throws {
                    _ = await present.add(1)
                    try await Task.sleep(nanoseconds: 2_000_000_000)
                    if M.shared, await present.add(0) > 1 { try await Task.sleep(nanoseconds: 100_000_000_000_000) }
                    _ = await present.add(-1)
                }

                @Test func first() async throws { try await meet() }
                @Test func second() async throws { try await meet() }

                """

            static let racing = """
                import Testing
                import M

                nonisolated(unsafe) var isTouched = false

                @Suite(.serialized) struct S {
                    @Test func first() { isTouched = true }
                    @Test func second() { #expect(!(M.shared && isTouched)) }
                }

                """

            static let disturbing = """
                import Foundation
                import Testing
                import M

                let lock = NSLock()

                func meet(_ own: String, _ other: String) {
                    if !M.shared { lock.lock() }
                    defer { if !M.shared { lock.unlock() } }
                    let path = "FOLDER/"
                    _ = FileManager.default.createFile(atPath: path + own, contents: nil)
                    defer { try? FileManager.default.removeItem(atPath: path + own) }
                    guard CHECK else { return Thread.sleep(forTimeInterval: 1) }
                    let end = Date().addingTimeInterval(5)
                    var isMet = false
                    while !isMet, Date() < end {
                        isMet = FileManager.default.fileExists(atPath: path + other)
                        if !isMet { Thread.sleep(forTimeInterval: 0.05) }
                    }
                    #expect(!isMet)
                    if isMet { Thread.sleep(forTimeInterval: 1) }
                }

                @Test func first() { meet("first", "second") }
                @Test func second() { meet("second", "first") }

                """

            static func manifest(testing targets: [Swift.String]) -> Swift.String {
                let tests = targets.map { #".testTarget(name: "\#($0)", dependencies: ["M"])"# }.joined(separator: ", ")
                return """
                    // swift-tools-version: 6.0
                    import PackageDescription

                    let package = Package(
                        name: "m",
                        products: [.library(name: "M", targets: ["M"])],
                        targets: [.target(name: "M"), \(tests)]
                    )

                    """
            }

            static func check(
                original: Swift.String,
                fork: Swift.String,
                tests: [Swift.String: Swift.String],
                replaced: [Swift.String: Swift.String]? = nil,
                silence: Swift.Int = 600
            ) async throws -> (
                failed: Swift.Bool,
                gaps: [(kind: Swift.String, file: Swift.String, symbol: Swift.String, message: Swift.String)],
                isWhole: Swift.Bool
            ) {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-fork-oracle-check", key: "", suffix: "")
                let root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-fork-oracle-check-"))
                defer { try? root.delete.recursive() }
                let upstream = "\(root.path)/upstream"
                let checkout = "\(root.path)/fork"
                let ours = replaced ?? tests
                for (side, value, files) in [(upstream, original, tests), (checkout, fork, ours)] {
                    try Rule.Application.Compose.make("\(side)/Sources/M")
                    let targets = Swift.Set(tests.keys.compactMap { $0.split(separator: "/").first.map(Swift.String.init) }).sorted()
                    for target in targets { try Rule.Application.Compose.make("\(side)/Tests/\(target)") }
                    try Rule.Application.Compose.write(Self.manifest(testing: targets), at: "\(side)/Package.swift")
                    try Rule.Application.Compose.write("public enum M { public static let shared = \(value) }\n", at: "\(side)/Sources/M/M.swift")
                    for (file, text) in files { try Rule.Application.Compose.write(text, at: "\(side)/Tests/\(file)") }
                    for arguments in Test.commits { try Test.git(arguments, at: side) }
                }
                try Test.git(["remote", "add", "origin", "https://github.com/rule-forks/a-m"], at: checkout)
                let inventory = "\(root.path)/inventory.json"
                try Rule.Application.Compose.write(
                    #"{"placement": [{"repository": "rule-forks/a-m", "class": "fork", "upstream": "\#(upstream)", "matches": "1.0.0"}]}"#,
                    at: inventory
                )
                try Rule.Application.Compose.write(#"{"version": "1.0.0", "builds": []}"#, at: "\(root.path)/comparison.json")
                let oracle = Rule.Application.Fork.Oracle(
                    work: "\(root.path)/work",
                    inventory: inventory,
                    comparison: "\(root.path)/comparison.json",
                    silence: silence
                )
                let checked = try await oracle.check(checkout)
                let gaps = try checked.lines.split(separator: "\n").map { try JSON.parse(Swift.String($0)) }
                return (
                    checked.failed,
                    gaps.map { (Swift.String($0["kind"]), Swift.String($0["file"]), Swift.String($0["symbol"]), Swift.String($0["message"])) },
                    ours.allSatisfy { Rule.CI.Command.text(atPath: "\(checkout)/Tests/\($0.key)") == $0.value }
                )
            }
        }
    }
#endif
