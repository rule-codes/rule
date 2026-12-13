import Command
import Git
import Rule
import Rule_Composition
import Testing

@testable import Rule_Command

extension Rule.Application.Tag {
    @Suite struct Test {
        static let snapshot: [Rule.Application.Tag.Pin] = [
            .init(name: "either", sha: "1111111111111111111111111111111111111111"),
            .init(name: "pair", sha: "2222222222222222222222222222222222222222"),
            .init(name: "testing", sha: "3333333333333333333333333333333333333333", tagged: false),
        ]

        static func results(_ states: [Swift.String: Rule.Composition.Result.State] = [:]) -> [Rule.Composition.Result] {
            snapshot.map {
                .init(
                    name: .init(_unchecked: $0.name),
                    sha: $0.sha,
                    platform: "linux",
                    state: states[$0.name] ?? .green,
                    detail: "its detail"
                )
            }
        }

        static func readiness(
            pair: Swift.String = #"{"repository":"rule-codes/pair","head":"2222222222222222222222222222222222222222","ready":true,"missing":[]}"#
        )
            throws -> Rule.Application.Tag.Readiness
        {
            try .init(
                #"{"ready":[{"repository":"rule-codes/either","head":"1111111111111111111111111111111111111111","ready":true,"missing":[]},"#
                    + pair + "]}"
            )
        }

        @Test
        func `a snapshot where every row is ready gives a tag for each row of the set, and none for a pinned dependency`() throws {
            let table = Rule.Application.Tag.Table(
                version: "0.1.0",
                snapshot: Self.snapshot,
                results: Self.results(),
                readiness: try Self.readiness(),
                existing: []
            )
            #expect(table.tags.map(\.name) == ["either", "pair"])
            #expect(table.tags.map(\.sha) == ["1111111111111111111111111111111111111111", "2222222222222222222222222222222222222222"])
            #expect(
                table.lines == [
                    "either 1111111111111111111111111111111111111111 may be tagged",
                    "pair 2222222222222222222222222222222222222222 may be tagged",
                    "testing 3333333333333333333333333333333333333333 pinned, not in the set",
                    "2 of 2 repositories may be tagged 0.1.0; 1 more are pinned for the check, 0 of them failing; every one may",
                ]
            )
        }

        @Test
        func `one row with a red allocation check in census stops the tag of every row`() throws {
            let table = Rule.Application.Tag.Table(
                version: "0.1.0",
                snapshot: Self.snapshot,
                results: Self.results(),
                readiness: try Self.readiness(
                    pair: #"{"repository":"rule-codes/pair","head":"2222222222222222222222222222222222222222","ready":false,"missing":["allocations: red"]}"#
                ),
                existing: []
            )
            #expect(table.tags.isEmpty)
            #expect(table.rows.map(\.may) == [true, false, false])
            #expect(table.rows[1].line == "pair 2222222222222222222222222222222222222222 may not be tagged: census: allocations: red")
            #expect(table.summary == "1 of 2 repositories may be tagged 0.1.0; 1 more are pinned for the check, 0 of them failing; no tag is made for any")
        }

        @Test
        func `a commit census did not read, a red composition, a failing dependency and a tag already there each stop every tag`() throws {
            let moved = Rule.Application.Tag.Table(
                version: "0.1.0",
                snapshot: Self.snapshot,
                results: Self.results(),
                readiness: try Self.readiness(
                    pair: #"{"repository":"rule-codes/pair","head":"4444444444444444444444444444444444444444","ready":true,"missing":[]}"#
                ),
                existing: []
            )
            #expect(moved.tags.isEmpty)
            #expect(moved.rows[1].reasons == ["census: it read 4444444, not this commit"])

            let unread = Rule.Application.Tag.Table(
                version: "0.1.0",
                snapshot: Self.snapshot,
                results: Self.results(),
                readiness: try Self.readiness(pair: #"{"repository":"rule-codes/pair","head":null,"ready":false,"missing":["no head read"]}"#),
                existing: []
            )
            #expect(unread.rows[1].reasons == ["census: no head read"])

            let red = Rule.Application.Tag.Table(
                version: "0.1.0",
                snapshot: Self.snapshot,
                results: Self.results(["either": .red]),
                readiness: try Self.readiness(),
                existing: []
            )
            #expect(red.tags.isEmpty)
            #expect(red.rows[0].reasons == ["the composition: red: its detail"])

            let dependency = Rule.Application.Tag.Table(
                version: "0.1.0",
                snapshot: Self.snapshot,
                results: Self.results(["testing": .notbuilt]),
                readiness: try Self.readiness(),
                existing: []
            )
            #expect(dependency.tags.isEmpty)
            #expect(dependency.rows.map(\.may) == [true, true, false])

            let existing = Rule.Application.Tag.Table(
                version: "0.1.0",
                snapshot: Self.snapshot,
                results: Self.results(),
                readiness: try Self.readiness(),
                existing: ["pair"]
            )
            #expect(existing.tags.isEmpty)
            #expect(existing.rows[1].reasons == ["it has the tag 0.1.0 already"])
        }

        @Test
        func `tag takes a version and a set, makes no tag without --push, and refuses a name that is no tag or no repository`() throws {
            let command = try Command.parse(
                Rule.Application.Tag.self,
                from: ["--version", "0.1.0", "--ready", "ready.json", "either", "pair"],
                initial: .init()
            )
            #expect(command.version == "0.1.0")
            #expect(command.repositories == ["either", "pair"])
            #expect(command.ready == "ready.json")
            #expect(!command.push)
            #expect(try Rule.Application.Tag.reference("0.1.0").description == "refs/tags/0.1.0")
            #expect(throws: Rule.Error.self) { try Rule.Application.Tag.reference("") }
            #expect(throws: Rule.Error.self) { try Rule.Application.Tag.reference("a b") }
            #expect(throws: Rule.Error.self) { try Rule.Application.Tag.names(["either", "either"]) }
            #expect(throws: Rule.Error.self) { try Rule.Application.Tag.names(["rule-codes/either"]) }
        }
    }
}
