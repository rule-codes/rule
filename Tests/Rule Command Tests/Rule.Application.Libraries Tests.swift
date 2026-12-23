#if Command
    import File_System
    import JSON
    import Rule
    import Testing

    @testable import Rule_Command

    @Suite struct `Rule.Application.Libraries Tests` {
        @Test func `the manifests of a directory are Package.swift and its version-specific ones`() throws {
            let anchor = try File.Path.Temporary.deterministic(prefix: "rule-libraries-tests", key: "", suffix: "")
            let root = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-libraries-"))"
            defer { Rule.Application.Sweep.remove(root) }
            try Rule.Application.Compose.make(root)
            for name in ["Package.swift", "Package@swift-6.0.swift", "Package.resolved", "Other.swift"] {
                try Rule.Application.Compose.write("", at: "\(root)/\(name)")
            }
            #expect(try Rule.Application.Libraries.manifests(in: root) == ["\(root)/Package.swift", "\(root)/Package@swift-6.0.swift"])
            #expect(try Rule.Application.Libraries.manifests(in: "\(root)/absent").isEmpty)
        }

        @Test func `a linked library maps to its apt package, one that libc holds to none, and an unknown one is named`() {
            let manifest = """
                .systemLibrary(name: "A")
                .linkTarget(linkerSettings: [.linkedLibrary("uuid", .when(platforms: [.linux])), .linkedLibrary("m"), .linkedLibrary("foo")])
                """
            let need = Rule.Application.Libraries.need(manifests: [manifest])
            #expect(need == .init(packages: ["uuid-dev"], unmapped: ["foo"], unknown: []))
        }

        @Test func `an apt provider is kept only when the map knows it`() {
            let manifest = #".systemLibrary(name: "S", providers: [.apt(["libsqlite3-dev", "evil-package"])])"#
            let other = #".linkedLibrary("z")"#
            let need = Rule.Application.Libraries.need(manifests: [manifest, other])
            #expect(need == .init(packages: ["libsqlite3-dev", "zlib1g-dev"], unmapped: [], unknown: ["evil-package"]))
        }
    }

    @Suite struct `Rule.Application.Sweep.Heads Tests` {
        typealias Heads = Rule.Application.Sweep.Heads

        @Test func `a repository with no head is left out, and a profile repository only of rule-codes`() throws {
            let lines = try Heads.parse(
                """
                {"name":"b","sha":"2"}
                {"name":".github","sha":"3"}
                {"name":"empty","sha":""}
                {"name":"a","sha":"1"}
                """
            )
            #expect(
                Heads.entries(lines: lines, organization: "rule-works") == [
                    .init(name: "b", owner: "rule-works", sha: "2"), .init(name: "a", owner: "rule-works", sha: "1"),
                ]
            )
            #expect(Heads.entries(lines: lines, organization: "rule-codes").count == 3)
        }

        @Test func `the file is sorted by name and a read short of the count is incomplete`() {
            let text = Heads.text([.init(name: "b", owner: "o", sha: "2"), .init(name: "a", owner: "o", sha: "1")])
            #expect(text == "[{\"name\":\"a\",\"owner\":\"o\",\"sha\":\"1\"},{\"name\":\"b\",\"owner\":\"o\",\"sha\":\"2\"}]\n")
            let described = Heads.text([.init(name: "a", owner: "o", sha: "1", description: "say \"hi\"\n")])
            #expect(described == "[{\"name\":\"a\",\"owner\":\"o\",\"sha\":\"1\",\"description\":\"say \\\"hi\\\"\\n\"}]\n")
            #expect(Heads.complete(read: 95, total: 100))
            #expect(!Heads.complete(read: 94, total: 100))
        }

        @Test func `a sweep that asks for the forks reads rule-forks once`() {
            #expect(Heads.organizations(["rule-codes"], forks: true) == ["rule-codes", "rule-forks"])
            #expect(Heads.organizations(["rule-codes", "rule-forks"], forks: true) == ["rule-codes", "rule-forks"])
            #expect(Heads.organizations(["rule-codes"], forks: false) == ["rule-codes"])
        }

        @Test func `the organizations read are those a census names, and the three when it names none`() throws {
            let named = try JSON.parse(#"{"reader":16,"owners":["rule-codes","rule-forks"],"heads":{}}"#)
            #expect(Heads.organizations(held: named) == ["rule-codes", "rule-forks"])
            #expect(Heads.organizations(held: try JSON.parse(#"{"reader":16,"heads":{}}"#)) == Heads.organizations)
            #expect(Heads.organizations(held: try JSON.parse(#"{"reader":16,"owners":[],"heads":{}}"#)) == Heads.organizations)
        }

        @Test func `a pin names the pushed head, or the commit given in its place`() throws {
            let pushed: [Heads.Entry] = [.init(name: "census", owner: "o", sha: "1"), .init(name: "rule", owner: "o", sha: "2")]
            let pinned = try Heads.pinned(["census", "rule=", "rule=9"], entries: pushed)
            #expect(pinned.map(\.name) == ["census", "rule", "rule"])
            #expect(pinned.map(\.sha) == ["1", "2", "9"])
            #expect(throws: (any Swift.Error).self) { try Heads.pinned(["absent"], entries: pushed) }
        }

        @Test func `a head asked for takes the place of the pushed one`() {
            let pushed: [Heads.Entry] = [.init(name: "a", owner: "o", sha: "1", description: "A"), .init(name: "b", owner: "o", sha: "2")]
            #expect(
                Heads.entries(pushed, at: "a@9 c@8") == [
                    .init(name: "a", owner: "o", sha: "9", description: "A"), .init(name: "b", owner: "o", sha: "2"),
                ]
            )
            #expect(Heads.entries(pushed, at: "") == pushed)
        }
    }
#endif
