#if Command
    import Git
    import JSON
    import Rule
    import Testing

    @testable import Rule_Fork

    @Suite struct `Rule.Fork.Own Tests` {
        typealias Own = Rule.Fork.Own

        static let fork = """
            @_exported import Clocks_Primitives
            import Foundation

            public typealias Clock = Clocks_Primitives.Clock

            extension Clock {
                /// Sleeps for the duration.
                public func sleep(for duration: Duration) async throws {
                    try await base.sleep(for: duration)
                }

                public var now: Instant { base.now }

                public static var immediate: Self { Self(base: .immediate) }
            }

            public func measure(_ body: () -> Void) -> Duration {
                let start = now()
                body()
                return now() - start
            }
            """

        @Test func `a typealias, a re-export and a forwarder count as nothing`() {
            let own = Own(files: [(path: "Sources/Clocks/Clock.swift", text: Self.fork)])
            #expect(own.declarations.map(\.name) == ["func measure"])
        }

        @Test func `a function with a body of its own counts with its lines`() {
            let own = Own(files: [(path: "Sources/Clocks/Clock.swift", text: Self.fork)])
            #expect(own.declarations == [.init(path: "Sources/Clocks/Clock.swift", line: 17, name: "func measure", lines: 5)])
            #expect(own.lines == 5)
        }

        @Test func `a type counts its header and its closing brace, and its members are walked`() {
            let text = """
                public struct Box {
                    public var value: Int
                    public typealias Value = Int
                    public init(value: Int) { self.init(raw: value) }
                }
                """
            let own = Own(files: [(path: "Box.swift", text: text)])
            #expect(own.declarations.map(\.name) == ["struct Box", "var Box.value"])
            #expect(own.declarations.map(\.lines) == [2, 1])
        }

        @Test func `a forwarder with two calls or a closure counts`() {
            let text = """
                func a() -> Int { f(g()) }
                func b() -> [Int] { xs.map { $0 } }
                func c() -> Int { x + y }
                var d: Int { get { base.d } set { base.d = newValue } }
                """
            let own = Own(files: [(path: "A.swift", text: text)])
            #expect(own.declarations.map(\.name) == ["func a", "func b", "func c"])
        }

        @Test func `a declaration under a condition is walked`() {
            let text = """
                #if os(Linux)
                public func a() { print(1); print(2) }
                #endif
                """
            let own = Own(files: [(path: "A.swift", text: text)])
            #expect(own.declarations.map(\.name) == ["func a"])
        }

        @Test func `the JSON line holds both counts`() {
            let subject = Rule.Fork.Oracle.Subject(
                repository: .init(owner: "rule-forks", name: "x"),
                revision: Git.Object.ID(rawValue: "abc0000000000000000000000000000000000000")!,
                upstream: "https://github.com/o/x",
                matches: "1.0.0"
            )
            let fork = Own(files: [(path: "A.swift", text: Self.fork)])
            let upstream = Own(files: [(path: "A.swift", text: "func a() { print(1); print(2) }\nlet b = 1 + 2\n")])
            let line = Own.json(fork: fork, upstream: upstream, of: subject).serialize()
            #expect(line.contains("\"declarations\":1"))
            #expect(line.contains("\"upstreamDeclarations\":2"))
            #expect(line.contains("\"upstreamLines\":2"))
        }

        @Test func `the lint's measure line counts the fork's own declarations and lines`() {
            let own = Own(files: [(path: "Sources/Clocks/Clock.swift", text: Self.fork)])
            #expect(
                own.measure(of: "rule-forks/x@abc")
                    == "rule codes lint: rule-forks/x@abc: measure: the fork's own code is 1 declaration in 5 lines "
                    + "that are not a typealias, a re-export or a one-call forwarder"
            )
        }
    }
#endif
