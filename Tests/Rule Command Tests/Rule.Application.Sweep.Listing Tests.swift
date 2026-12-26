#if Command && !os(Windows)
    import File_System
    import Git
    import JSON
    import Rule
    import Rule_Composition
    import Rule_Sweep
    import Sweep
    import Testing

    @testable import Rule_Command

    @Suite struct `Rule.Application.Sweep.Listing Tests` {
        typealias Listing = Rule.Application.Sweep.Listing
        typealias Form = `Rule.Application.Sweep.Form Tests`

        static let chain = [("app", "core"), ("core", "leaf"), ("leaf", ""), ("unrelated", "")]

        static func folder() throws -> Swift.String {
            let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-listing-tests", key: "", suffix: "")
            return "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-listing-"))"
        }

        static func list(in work: Swift.String) async throws -> Rule::Rule.Sweep.List {
            var entries: [Rule::Rule.Sweep.List.Entry] = []
            for (name, dependency) in chain {
                let sha = try await Form.package(name, taking: dependency, in: "\(work)/origin/rule-codes")
                entries.append(.init(name: name, sha: try #require(Git.Object.ID(rawValue: sha)), role: name == "leaf" ? .outside : .row))
            }
            return try .init(entries)
        }

        static func move(_ name: Swift.String, in work: Swift.String) async throws -> Git.Object.ID {
            let root = "\(work)/origin/rule-codes/\(name)"
            try Rule.Application.Compose.write("public let \(name) = 2\n", at: "\(root)/Sources/\(name)_module/\(name)_module.swift")
            return try #require(Git.Object.ID(rawValue: try await `Rule.Application.Sweep.Pinned Tests`.commit(in: root)))
        }

        static func start(_ list: Rule::Rule.Sweep.List, in run: Swift.String) throws -> [Swift.String: Rule.Application.Sweep.Head] {
            try Rule.Application.Compose.make(run)
            try Rule.Application.Compose.write(list.text, at: "\(run)/list.json")
            try Rule.Application.Compose.write(Rule.Application.Sweep.Heads.text(Rule.Application.Sweep.Heads.entries(of: list)), at: "\(run)/heads.json")
            return try Rule.Application.Sweep.heads("\(run)/heads.json")
        }

        static func graph(
            of heads: [Swift.String: Rule.Application.Sweep.Head],
            into fleet: Swift.String,
            from work: Swift.String
        ) async throws -> [Swift.String: Rule::Rule.Composition.Plan.Node] {
            for (name, head) in heads { try await Rule.Application.Sweep.fetch(name, at: head, into: fleet, site: "\(work)/origin") }
            let nodes = try await Rule.Application.Sweep.Graph.nodes(fleet: fleet, heads: heads, inventory: .init(rows: []))
            return Dictionary(nodes.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        }

        static func result(_ name: Swift.String, at head: Rule.Application.Sweep.Head, by measuring: Rule.Application.Sweep.Measuring) throws -> Sweep::Sweep.Result {
            var result = try Sweep::Sweep.Result(
                json: JSON.parse(#"{"name":"\#(name)","owner":"\#(head.owner)","sha":"\#(head.sha)","state":"green","detail":"its tests pass","part":"1","tests":1,"passed":1}"#)
            )
            result.measurement = measuring.measurement(of: name, check: "tests", roots: [], checkouts: "")
            return result
        }

        @Test
        func `main moves while a list is measured, and every job still reads the list's commits`() async throws {
            let work = try Self.folder()
            defer { Rule.Application.Sweep.remove(work) }
            let list = try await Self.list(in: work)
            let heads = try Self.start(list, in: "\(work)/run")
            let before = try await Self.graph(of: heads, into: "\(work)/first", from: work)

            let moved = try await Self.move("leaf", in: work)
            _ = try await Self.move("core", in: work)
            let after = try await Self.graph(of: heads, into: "\(work)/second", from: work)

            for (name, _) in Self.chain {
                let first = try #require(Rule::Rule.Sweep.Subject(name, in: before))
                let second = try #require(Rule::Rule.Sweep.Subject(name, in: after))
                #expect(first == second)
            }
            let root = "\(work)/second/app"
            let pinned = Rule.Application.Sweep.Pinned(heads: heads, graph: after, directory: "\(work)/pinned", versions: list.resolved)
            try await pinned.pin(root, to: ["app"], site: "\(work)/origin")
            try Rule.Application.Sweep.Form.apply(to: root)
            _ = try await Form.run(["swift", "package", "resolve"], in: root)
            #expect(try Rule.Application.Sweep.Pinned.mismatch(in: "\(root)/.build/checkouts", at: heads, mirrors: pinned.directory) == nil)
            let taken = try Rule::Rule.Composition.text(at: File.Path("\(root)/.build/checkouts/leaf/Sources/leaf_module/leaf_module.swift"))
            #expect(taken == "public let leaf = 1\n")
            #expect(heads["leaf"]?.sha != moved.description)

            try pinned.unpin(root)
            for file in [Rule.Application.Sweep.Pinned.file, Rule.Application.Sweep.Pinned.listed, Rule.Application.Sweep.Pinned.resolved] {
                #expect(!File.System.Stat.exists(at: File.Path("\(root)/\(file)")))
            }
        }

        @Test
        func `another commit of one package measures again only that package and what stands on it`() async throws {
            let work = try Self.folder()
            defer { Rule.Application.Sweep.remove(work) }
            let list = try await Self.list(in: work)
            let heads = try Self.start(list, in: "\(work)/run")
            let names = Self.chain.map(\.0)
            let first = Rule.Application.Sweep.Measuring(graph: try await Self.graph(of: heads, into: "\(work)/first", from: work), version: "swift version 6.4.4", machine: "image")
            let shard = try #require(try Listing.Shard(in: "\(work)/run", id: "1", measuring: first, kinds: []))
            let line = try JSON.parse(#"{"name":"any","state":"green","detail":"valid"}"#)
            for name in names {
                try shard.keep(try Self.result(name, at: try #require(heads[name]), by: first), platform: "linux", check: "tests")
                let own = JSON.object((line.object ?? []).map { ($0.key, $0.key == "name" ? .string(name) : $0.value) })
                try shard.keep(own, as: "validate", of: name, owner: "rule-codes", check: "validate:1")
            }
            try Listing(list: list, work: "\(work)/run").remember(in: "\(work)/sweeps", run: "runs/1", started: "then")

            let next = try list.replacing("core", with: try await Self.move("core", in: work))
            #expect(next.digest != list.digest)
            let heads2 = try Self.start(next, in: "\(work)/next")
            for kind in ["linux", "validate"] {
                let kept = try Rule::Rule.Composition.text(at: File.Path("\(work)/sweeps/listed/\(kind).jsonl"))
                try Rule.Application.Compose.write(kept, at: "\(work)/next/listed-\(kind).jsonl")
            }
            let graph = try await Self.graph(of: heads2, into: "\(work)/second", from: work)
            let second = Rule.Application.Sweep.Measuring(graph: graph, version: "swift version 6.4.4", machine: "image")
            let again = try #require(try Listing.Shard(in: "\(work)/next", id: "1", measuring: second, kinds: ["validate"]))
            var reuse = Rule.Application.Sweep.Reuse()
            reuse.platform = "linux"
            reuse.compiler = "swift version 6.4.4"
            reuse.machine = "image"

            let checked = try names.filter { try again.lines(of: $0, owner: "rule-codes", checks: [("validate", "validate:1")]) != nil }
            #expect(checked.sorted() == ["leaf", "unrelated"])
            let listing = try #require(try Listing(in: "\(work)/next"))
            let results = try reuse.results(of: names, heads: heads2, graph: graph, on: listing, stored: .init(), check: "tests")
            #expect(results.map(\.name).sorted() == ["leaf", "unrelated"])
            #expect(results.allSatisfy { $0.origin?.run == "runs/1" })
            #expect(try Listing.tested([], in: "\(work)/next") == ["app", "core", "unrelated"])
            #expect(try Listing.tested(["leaf app"], in: "\(work)/next") == ["leaf", "app"])
        }

        @Test
        func `a package of the fleet that the list lacks is named, one from outside is not`() async throws {
            let list = try Rule::Rule.Sweep.List([.init(name: "app", sha: try #require(Git.Object.ID(rawValue: Swift.String(repeating: "a", count: 40))))])
            let node = Rule::Rule.Composition.Plan.Node(name: "app", kind: nil, files: 0, dependencies: [], outside: ["rule-codes/core", "swiftlang/swift-syntax"])
            #expect(Listing(list: list, work: "").strangers(among: [node]) == ["app takes rule-codes/core"])
        }

        @Test
        func `the records of a run name the list's digest, and a result measured off the list is held`() async throws {
            let work = try Self.folder()
            defer { Rule.Application.Sweep.remove(work) }
            let sha = Swift.String(repeating: "a", count: 40)
            let list = try Rule::Rule.Sweep.List([.init(name: "app", sha: try #require(Git.Object.ID(rawValue: sha)))])
            _ = try Self.start(list, in: work)
            let listing = try #require(try Listing(in: work))
            for name in ["now-7", "now-17"] {
                try Rule.Application.Compose.make("\(work)/records/linux-probe")
                try Rule.Application.Compose.write(#"{"platform":"linux"}"#, at: "\(work)/records/linux-probe/\(name).json")
            }
            #expect(try listing.name(records: "\(work)/records", of: "https://host/actions/runs/7") == 1)
            #expect(Swift.String(try Rule.Application.Sweep.read("\(work)/records/linux-probe/now-7.json")["list"]) == list.digest)
            #expect(try Rule.Application.Sweep.read("\(work)/records/linux-probe/now-17.json")["list"].isNull)

            try Rule.Application.Compose.write(#"{"name":"app","sha":"\#(Swift.String(repeating: "b", count: 40))","state":"green","detail":""}"# + "\n", at: "\(work)/validate-1.jsonl")
            try listing.hold()
            #expect(Swift.String(try #require(try Rule.Application.Sweep.lines("\(work)/validate-1.jsonl").first)["state"]) == "notrun")
            #expect(throws: Rule::Rule.Error.self) { try Rule.Application.Sweep.Heads.verified(list.text, as: Swift.String(repeating: "0", count: 64)) }
        }
    }
#endif
