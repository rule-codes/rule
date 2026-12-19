import JSON
import Rule
import Testing

@testable import Rule_Command

@Suite struct `Rule.Application.Libraries Tests` {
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
}
