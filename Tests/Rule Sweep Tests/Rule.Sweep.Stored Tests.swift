#if Command
    import JSON
    import Rule
    import Rule_Composition
    import Rule_Sweep
    import Sweep
    import Testing

    @Suite struct `Rule.Sweep.Stored Tests` {
        typealias Node = Rule.Composition.Plan.Node

        static let origin = Sweep.Result.Origin(run: "run/1", at: "2026-12-24T10:00:00Z")

        static func graph(app: Swift.String = "a", core: Swift.String = "c", base: Swift.String = "b") -> [Swift.String: Node] {
            [
                "app": .init(name: "app", kind: nil, files: 1, dependencies: ["core"], content: app, outside: ["swiftlang/swift-syntax"]),
                "core": .init(name: "core", kind: nil, files: 1, dependencies: ["base"], content: core),
                "base": .init(name: "base", kind: nil, files: 1, dependencies: [], content: base),
            ]
        }

        static func result(_ state: Sweep.State, passed: Swift.Int = 3, detail: Swift.String = "its tests pass") throws -> Sweep.Result {
            var result = try Sweep.Result(
                json: JSON.parse(#"{"name":"app","owner":"stack","state":"\#(state)","detail":"\#(detail)","part":"macos-1","tests":3,"passed":\#(passed)}"#)
            )
            result.measurement = Rule.Sweep.Subject("app", in: graph())?
                .measurement(resolved: ["swiftlang/swift-syntax": "604"], compiler: "swift 6.4.4", machine: "macos27 1", check: "macos debug tests:1")
            return result
        }

        static func found(
            _ stored: Rule.Sweep.Stored,
            graph: [Swift.String: Node] = graph(),
            newest: Swift.String = "604",
            compiler: Swift.String = "swift 6.4.4",
            machine: Swift.String = "macos27 1",
            check: Swift.String = "macos debug tests:1"
        ) -> Sweep.Result? {
            stored.result(of: "app", owner: "stack", in: graph, newest: ["swiftlang/swift-syntax": newest], compiler: compiler, machine: machine, check: check)
        }

        static func stored(_ results: [Sweep.Result]) -> Rule.Sweep.Stored {
            var stored = Rule.Sweep.Stored()
            for result in results { _ = stored.keep([result], origin: origin) }
            return stored
        }

        @Test func `a pass and a failure are reused while nothing they were measured on has changed, with their run and date`() throws {
            for state in [Sweep.State.green, .red] {
                let stored = Self.stored([try Self.result(state)])
                #expect(Self.found(stored)?.state == state)
                #expect(Self.found(stored)?.origin == Self.origin)
                #expect(try Rule.Sweep.Stored(json: stored.json) == stored)
                #expect(try Rule.Sweep.Stored(json: JSON.parse(stored.text)) == stored)
            }
        }

        @Test func `a change in any part of the key asks for a new run, one in a package far beneath included`() throws {
            let stored = Self.stored([try Self.result(.green)])
            #expect(Self.found(stored, graph: Self.graph(app: "a2")) == nil)
            #expect(Self.found(stored, graph: Self.graph(core: "c2")) == nil)
            #expect(Self.found(stored, graph: Self.graph(base: "b2")) == nil)
            #expect(Self.found(stored, newest: "605") == nil)
            #expect(Self.found(stored, compiler: "swift 6.4.5") == nil)
            #expect(Self.found(stored, machine: "macos27 2") == nil)
            #expect(Self.found(stored, check: "macos debug tests:2") == nil)
            #expect(Self.found(stored, check: "macos release tests:1") == nil)
        }

        @Test func `a package that newly names another from outside, or a new dependency, asks for a new run`() throws {
            let stored = Self.stored([try Self.result(.green)])
            var graph = Self.graph()
            graph["core"]?.outside = ["apple/swift-nio"]
            #expect(Self.found(stored, graph: graph) == nil)
            graph = Self.graph()
            graph["core"]?.dependencies = []
            #expect(Self.found(stored, graph: graph) == nil)
        }

        @Test func `what did not run, did not build, proves nothing or has no key is never reused`() throws {
            for state in [Sweep.State.notrun, .notbuilt, .excepted, .empty, .offplatform] {
                #expect(Self.found(Self.stored([try Self.result(state)])) == nil, "\(state)")
            }
            #expect(Self.found(Self.stored([try Self.result(.green, passed: 2)])) == nil)
            var bare = try Self.result(.green)
            bare.measurement = nil
            #expect(Self.found(Self.stored([bare])) == nil)
        }

        @Test func `two outcomes with one key are named as a difference, and neither is reused`() throws {
            var stored = Self.stored([try Self.result(.green)])
            let differences = stored.keep([try Self.result(.red)], origin: .init(run: "run/2", at: "2026-12-25T10:00:00Z"))
            #expect(differences.count == 1)
            #expect(differences.first?.contains("run/1") == true && differences.first?.contains("run/2") == true)
            #expect(Self.found(stored) == nil)
        }

        @Test func `a reused result is not kept again, so its origin stays`() throws {
            var stored = Self.stored([try Self.result(.green)])
            let reused = try #require(Self.found(stored))
            #expect(stored.keep([reused], origin: .init(run: "run/2", at: "2026-12-25T10:00:00Z")).isEmpty)
            #expect(Self.found(stored)?.origin == Self.origin)
        }

        @Test func `a package that returns to an earlier content finds its earlier result`() throws {
            var later = try Self.result(.red)
            later.measurement = Rule.Sweep.Subject("app", in: Self.graph(app: "a2"))?
                .measurement(resolved: ["swiftlang/swift-syntax": "604"], compiler: "swift 6.4.4", machine: "macos27 1", check: "macos debug tests:1")
            let stored = Self.stored([try Self.result(.green), later])
            #expect(Self.found(stored)?.state == .green)
            #expect(Self.found(stored, graph: Self.graph(app: "a2"))?.state == .red)
        }
    }
#endif
