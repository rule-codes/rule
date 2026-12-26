#if Command && !os(Windows)
    import Path
    import Rule
    import Rule_Composition
    import Rule_Fork
    import Testing

    @testable import Rule_Command

    @Suite struct `Rule.Application.Fork.Input Tests` {
        typealias Input = Rule.Application.Fork.Input
        typealias Side = Rule.Application.Fork.Input.Side

        static let main = """
            import Box

            Same(
                make: { random in random.number(0...99) },
                show: { "\\($0)" },
                causes: [("a multiple of ten", { $0 % 10 == 0 ? $0 + 1 : $0 })],
                operations: [("double", { "\\(double($0))" }), ("half", { try half($0) })]
            ).run()
            """

        static func box(_ double: Swift.String, _ half: Swift.String) -> Swift.String {
            """
            public struct Odd: Error {}
            public func double(_ number: Int) -> Int { \(double) }
            public func half(_ number: Int) throws -> String { \(half) }
            """
        }

        static func sides(_ work: Swift.String, main: Swift.String = Self.main, original: Swift.String, fork: Swift.String) async throws -> (original: Side, fork: Side) {
            try Rule.Application.Compose.make("\(work)/folder")
            try Rule.Application.Compose.write(main, at: "\(work)/folder/main.swift")
            var built: [Side] = []
            for (name, source) in [("original", original), ("fork", fork)] {
                let package = "\(work)/\(name)/Box"
                try Rule.Application.Compose.make("\(package)/Sources/Box")
                try Rule.Application.Compose.write(source, at: "\(package)/Sources/Box/Box.swift")
                try Rule.Application.Compose.write(
                    """
                    // swift-tools-version: 5.9
                    import PackageDescription
                    let package = Package(
                        name: "Box",
                        products: [
                            .library(name: "Box", targets: ["Box"]),
                            .library(name: "Box-Static", type: .static, targets: ["Box"]),
                            .library(name: "Box-Dynamic", type: .dynamic, targets: ["Box"]),
                        ],
                        targets: [.target(name: "Box")]
                    )
                    """,
                    at: "\(package)/Package.swift"
                )
                try await Side.lay(package, with: "\(work)/folder", into: "\(work)/\(name)/same")
                built.append(try await Side(built: "\(work)/\(name)/same", seed: 1, until: Swift.ContinuousClock.now.advanced(by: .seconds(600))))
            }
            return (built[0], built[1])
        }

        @Test func `a difference is known by its cause, a fault beside it is a gap, and a trap is an answer`() async throws {
            let work = try Rule.Application.Fork.work("", tool: "input-test", for: "a/Box")
            defer { Rule.Application.Sweep.remove(work) }
            let sides = try await Self.sides(
                work,
                original: Self.box("number * 2", "if number % 2 == 1 { throw Odd() }; return String(number / 2)"),
                fork: Self.box(
                    "number % 10 == 0 ? 0 : number == 33 ? 67 : number * 2",
                    "if number % 2 == 1 { throw Odd() }; precondition(number != 44); return String(number / 2)"
                )
            )
            let gaps = try await Input.gaps(sides, from: 0, count: 400)
            #expect(gaps.first?.cause == "a multiple of ten")
            let others = gaps.dropFirst()
            #expect(!others.contains { !$0.cause.isEmpty })
            let doubled = others.filter { $0.message.hasSuffix("the input: 33") }
            let halved = others.filter { $0.message.hasSuffix("the input: 44") }
            #expect(!doubled.isEmpty && !halved.isEmpty && doubled.count + halved.count == others.count)
            #expect(!doubled.contains { !$0.message.contains("double: the original gives 66; the fork gives 67") })
            #expect(!halved.contains { !$0.message.contains("half: the original gives 22; the fork ends") })
            let again = try await Input.gaps(sides, from: 0, count: 400)
            #expect(again == gaps)
        }

        @Test func `a difference that does not come back gets no cause, and shows what both sides gave then`() async throws {
            let work = try Rule.Application.Fork.work("", tool: "input-once-test", for: "a/Box")
            defer { Rule.Application.Sweep.remove(work) }
            let once = "mkdir(\"\(work)/once\", 0o700) == 0"
            let sides = try await Self.sides(
                work,
                original: Self.box("number * 2", "String(number / 2)"),
                fork: "import Foundation\n"
                    + Self.box("number % 10 == 0 ? 0 : number == 33 ? 67 : number == 44 && \(once) ? 1 : number * 2", "String(number / 2)")
            )
            let gaps = try await Input.gaps(sides, from: 0, count: 400)
            let gone = gaps.filter { $0.message.contains("did not come back") }
            #expect(gone.count == 1 && gone.allSatisfy { $0.cause.isEmpty })
            #expect(
                gone.first?.message.hasSuffix(
                    "(1 did not come back, 0 of them next to another), double: the original gives 88; the fork gives 1; the input: 44"
                ) == true
            )
            let cause = gaps.filter { !$0.cause.isEmpty }
            #expect(cause.map(\.cause) == ["a multiple of ten"])
            #expect(!Swift.Set(cause.flatMap(\.numbers)).isSuperset(of: gone.flatMap(\.numbers)))
            #expect(gaps.contains { $0.message.hasSuffix("the fork gives 67; the input: 33") })
        }

        @Test func `a program that imports Testing finds its library and answers`() async throws {
            let work = try Rule.Application.Fork.work("", tool: "input-testing-test", for: "a/Box")
            defer { Rule.Application.Sweep.remove(work) }
            let main = """
                import Box
                import Testing

                Same(
                    make: { random in random.number(0...99) },
                    show: { "\\($0)" },
                    causes: [],
                    operations: [("double", { "\\(double($0)) \\(Test.current == nil)" })]
                ).run()
                """
            let sides = try await Self.sides(
                work,
                main: main,
                original: Self.box("number * 2", "String(number / 2)"),
                fork: Self.box("number + number", "String(number / 2)")
            )
            #expect(sides.fork.operations == ["double"])
            let gaps = try await Input.gaps(sides, from: 0, count: 20)
            #expect(gaps.isEmpty)
        }

        @Test func `a patch of the platform changes the original, and one that does not apply is refused`() async throws {
            let work = try Rule.Application.Fork.work("", tool: "input-patch-test", for: "a/Box")
            defer { Rule.Application.Sweep.remove(work) }
            try Rule.Application.Compose.make("\(work)/folder")
            try Rule.Application.Compose.make("\(work)/original")
            try Rule.Application.Compose.write("one\n", at: "\(work)/original/Box.swift")
            let end = Swift.ContinuousClock.now.advanced(by: .seconds(60))
            #expect(try await !Side.adapt("\(work)/original", with: "\(work)/folder", until: end))
            try Rule.Application.Compose.write(
                "--- a/Box.swift\n+++ b/Box.swift\n@@ -1 +1 @@\n-one\n+two\n",
                at: "\(work)/folder/\(Side.patch)"
            )
            #expect(try await Side.adapt("\(work)/original", with: "\(work)/folder", until: end))
            #expect(Rule.CI.Command.text(atPath: "\(work)/original/Box.swift") == "two\n")
            await #expect(throws: Rule::Rule.Error.self) {
                try await Side.adapt("\(work)/original", with: "\(work)/folder", until: end)
            }
        }

        @Test func `a link in the folder is followed, so the program holds the file it names`() async throws {
            let work = try Rule.Application.Fork.work("", tool: "input-link-test", for: "a/Box")
            defer { Rule.Application.Sweep.remove(work) }
            try Rule.Application.Compose.make("\(work)/fork/Box")
            try Rule.Application.Compose.make("\(work)/fork/Tests")
            try Rule.Application.Compose.make("\(work)/fork/folder")
            try Rule.Application.Compose.write(
                "// swift-tools-version: 5.9\nimport PackageDescription\nlet package = Package(name: \"Box\")\n",
                at: "\(work)/fork/Box/Package.swift"
            )
            try Rule.Application.Compose.write("let shared = 1\n", at: "\(work)/fork/Tests/Shared.swift")
            try Rule::Rule.Composition.link(at: "\(work)/fork/folder/Shared.swift", to: "../Tests/Shared.swift")
            try await Side.lay("\(work)/fork/Box", with: "\(work)/fork/folder", into: "\(work)/elsewhere/deeper/same")
            #expect(Rule.CI.Command.text(atPath: "\(work)/elsewhere/deeper/same/Sources/Shared.swift") == "let shared = 1\n")
        }

        @Test func `the traits the folder states build both sides in place of the default traits`() async throws {
            let work = try Rule.Application.Fork.work("", tool: "input-traits-test", for: "a/Box")
            defer { Rule.Application.Sweep.remove(work) }
            try Rule.Application.Compose.make("\(work)/folder")
            try Rule.Application.Compose.write(
                """
                import Box

                Same(
                    make: { random in random.number(0...99) },
                    show: { "\\($0)" },
                    causes: [],
                    operations: [("lid", { _ in lid() })]
                ).run()
                """,
                at: "\(work)/folder/main.swift"
            )
            try Rule.Application.Compose.write("Lid\n", at: "\(work)/folder/traits")
            var built: [Side] = []
            for (name, answer) in [("original", "open"), ("fork", "shut")] {
                let package = "\(work)/\(name)/Box"
                try Rule.Application.Compose.make("\(package)/Sources/Box")
                try Rule.Application.Compose.write(
                    """
                    public func lid() -> String {
                        #if Lid
                            "\(answer)"
                        #else
                            "none"
                        #endif
                    }
                    """,
                    at: "\(package)/Sources/Box/Box.swift"
                )
                try Rule.Application.Compose.write(
                    """
                    // swift-tools-version: 6.1
                    import PackageDescription
                    let package = Package(
                        name: "Box",
                        products: [.library(name: "Box", targets: ["Box"])],
                        traits: ["Lid"],
                        targets: [.target(name: "Box")]
                    )
                    """,
                    at: "\(package)/Package.swift"
                )
                try await Side.lay(package, with: "\(work)/folder", into: "\(work)/\(name)/same")
                #expect(Rule.CI.Command.text(atPath: "\(work)/\(name)/same/Sources/traits") == nil)
                built.append(try await Side(built: "\(work)/\(name)/same", seed: 1, until: Swift.ContinuousClock.now.advanced(by: .seconds(600))))
            }
            let gaps = try await Input.gaps((built[0], built[1]), from: 0, count: 2)
            #expect(gaps.count == 2)
            #expect(gaps.allSatisfy { $0.message.contains("lid: the original gives open; the fork gives shut") })
        }
    }
#endif
