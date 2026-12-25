#if Command
    import Command
    import Git
    import Rule
    import Rule_Composition
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Tag {
        @Suite struct Test {
            static let either = "1111111111111111111111111111111111111111"
            static let pair = "2222222222222222222222222222222222222222"
            static let json = "3333333333333333333333333333333333333333"
            static let testing = "4444444444444444444444444444444444444444"

            static let snapshot: [Rule.Application.Tag.Pin] = [
                .init(name: "either", sha: either),
                .init(name: "pair", sha: pair),
                .init(name: "json", sha: json),
                .init(name: "testing", sha: testing, role: .outside),
            ]

            static let takes: [Swift.String: Swift.Set<Swift.String>] = [
                "either": [],
                "pair": ["either"],
                "json": ["pair", "testing"],
                "testing": [],
            ]

            static func results(_ states: [Swift.String: Rule.Composition.Result.State] = [:]) -> [Rule.Composition.Result] {
                snapshot.map {
                    .init(
                        name: .init(_unchecked: $0.name),
                        sha: Git.Object.ID(rawValue: $0.sha),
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
                        + #"{"repository":"rule-codes/json","head":"3333333333333333333333333333333333333333","ready":true,"missing":[]},"#
                        + pair + "]}"
                )
            }

            static func table(
                snapshot: [Rule.Application.Tag.Pin] = snapshot,
                takes: [Swift.String: Swift.Set<Swift.String>] = takes,
                results: [Rule.Composition.Result] = results(),
                readiness: Rule.Application.Tag.Readiness,
                manifests: [Swift.String: [Swift.String]] = [:]
            ) -> Rule.Application.Tag.Table {
                .init(
                    version: "0.1.0",
                    snapshot: snapshot,
                    takes: takes,
                    reasons: Rule.Application.Tag.Table.reasons(of: snapshot, results: results, readiness: readiness, manifests: manifests)
                )
            }

            @Test
            func `the closed rows that are ready may be tagged while an open row of the same set is not`() throws {
                let table = Self.table(readiness: try Self.readiness())
                #expect(table.rows.filter(\.may).map(\.pin.name) == ["either", "pair"])
                #expect(table.rows.filter(\.may).map(\.pin.sha) == [Self.either, Self.pair])
                #expect(
                    table.lines == [
                        "either \(Self.either) closed, may be tagged",
                        "json \(Self.json) open, may not be tagged: it takes testing, not tagged 0.1.0 and not closed",
                        "pair \(Self.pair) closed, may be tagged",
                        "testing \(Self.testing) has no tag 0.1.0 and is not in the set",
                        "2 of 3 rows are closed; 2 may be tagged 0.1.0; 1 more have no tag and are not in the set",
                    ]
                )
            }

            @Test
            func `an untagged dependency two levels down keeps a row open, and the table names each repository between them`() throws {
                let snapshot: [Rule.Application.Tag.Pin] = [
                    .init(name: "either", sha: Self.either),
                    .init(name: "json", sha: Self.json),
                    .init(name: "pair", sha: Self.pair, role: .outside),
                    .init(name: "testing", sha: Self.testing, role: .outside),
                ]
                let takes: [Swift.String: Swift.Set<Swift.String>] = ["either": [], "json": ["pair"], "pair": ["either", "testing"], "testing": []]
                let closure = Rule.Application.Tag.Closure(snapshot: snapshot, takes: takes)
                #expect(closure.closed == ["either"])
                #expect(closure.reach(of: "json") == ["pair", "either", "testing"])
                #expect(closure.open(of: "json") == ["pair", "testing"])
                let table = Rule.Application.Tag.Table(version: "0.1.0", snapshot: snapshot, takes: takes, reasons: [:])
                #expect(table.rows.filter(\.may).map(\.pin.name) == ["either"])
                #expect(table.rows[1].line("0.1.0") == "json \(Self.json) open, may not be tagged: it takes pair, testing, not tagged 0.1.0 and not closed")

                var released = snapshot
                released[3].role = .released
                let half = Rule.Application.Tag.Closure(snapshot: released, takes: takes)
                #expect(half.open(of: "json") == ["pair"])
                released[2].role = .released
                let whole = Rule.Application.Tag.Table(version: "0.1.0", snapshot: released, takes: takes, reasons: [:])
                #expect(whole.rows.filter(\.may).map(\.pin.name) == ["either", "json"])
                #expect(whole.rows[2].line("0.1.0") == "pair \(Self.pair) has the tag 0.1.0")
                #expect(whole.summary == "2 of 2 rows are closed; 2 may be tagged 0.1.0; 2 more have the tag already")
            }

            @Test
            func `a row that may not be tagged stops the rows that take it and no other row`() throws {
                let snapshot = Self.snapshot.map { Rule.Application.Tag.Pin(name: $0.name, sha: $0.sha, role: $0.name == "testing" ? .released : .row) }
                let red = Self.table(
                    snapshot: snapshot,
                    readiness: try Self.readiness(
                        pair: #"{"repository":"rule-codes/pair","head":"2222222222222222222222222222222222222222","ready":false,"missing":["allocations: red"]}"#
                    )
                )
                #expect(red.rows.filter(\.may).map(\.pin.name) == ["either"])
                #expect(red.rows.map(\.closed) == [true, true, true, false])
                #expect(red.rows[2].line("0.1.0") == "pair \(Self.pair) closed, may not be tagged: census: allocations: red")
                #expect(red.rows[1].line("0.1.0") == "json \(Self.json) closed, may not be tagged: it takes pair, not to be tagged in this run")
                #expect(red.summary == "3 of 3 rows are closed; 1 may be tagged 0.1.0; 1 more have the tag already")

                let moved = Self.table(
                    snapshot: snapshot,
                    readiness: try Self.readiness(
                        pair: #"{"repository":"rule-codes/pair","head":"5555555555555555555555555555555555555555","ready":true,"missing":[]}"#
                    )
                )
                #expect(moved.rows[2].reasons == ["census: it read 5555555, not this commit"])

                let unread = Self.table(
                    snapshot: snapshot,
                    readiness: try Self.readiness(pair: #"{"repository":"rule-codes/pair","head":null,"ready":false,"missing":["no head read"]}"#)
                )
                #expect(unread.rows[2].reasons == ["census: no head read"])

                let failed = Self.table(snapshot: snapshot, results: Self.results(["json": .red]), readiness: try Self.readiness())
                #expect(failed.rows.filter(\.may).map(\.pin.name) == ["either", "pair"])
                #expect(failed.rows[1].reasons == ["the composition: red: its detail"])

                let manifest = Self.table(snapshot: snapshot, readiness: try Self.readiness(), manifests: ["either": ["its manifest names byte by branch"]])
                #expect(manifest.rows.filter(\.may).map(\.pin.name) == [])
                #expect(manifest.rows[0].reasons == ["its manifest names byte by branch"])
                #expect(manifest.rows[2].waits == ["either"])
                #expect(manifest.rows[1].waits == ["either", "pair"])
            }

            @Test
            func `two rows that take each other are open, and a failing dependency that has the tag is named on its own line`() throws {
                let snapshot: [Rule.Application.Tag.Pin] = [
                    .init(name: "either", sha: Self.either),
                    .init(name: "pair", sha: Self.pair),
                    .init(name: "testing", sha: Self.testing, role: .released),
                ]
                let table = Rule.Application.Tag.Table(
                    version: "0.1.0",
                    snapshot: snapshot,
                    takes: ["either": ["pair", "testing"], "pair": ["either"], "testing": []],
                    reasons: ["testing": ["the composition: notbuilt: its detail"]]
                )
                #expect(table.rows.filter(\.may).map(\.pin.name) == [])
                #expect(table.rows[0].open == ["pair"])
                #expect(table.rows[1].open == ["either"])
                #expect(table.rows[2].line("0.1.0") == "testing \(Self.testing) has the tag 0.1.0, and it fails: the composition: notbuilt: its detail")
            }

            @Test
            func `the manifest of a tagged commit names the version for every rule-codes dependency and leaves the rest as it is`() throws {
                let main = """
                    let package = Package(
                        name: "pair",
                        dependencies: [
                            .package(url: "https://github.com/rule-codes/either", branch: "main"),
                            .package(url: "https://github.com/rule-codes/text.git", branch: "main", traits: ["Byte"]),
                            .package(
                                url: "https://github.com/rule-codes/standard-library-extensions",
                                branch: "main"
                            ),
                            .package(url: "https://github.com/swiftlang/swift-syntax.git", "604.0.0"..<"605.0.0"),
                            .package(url: "https://github.com/apple/swift-log", branch: "main"),
                            .package(url: "https://github.com/rule-codes/json", from: "0.1.0"),
                            .package(path: "../branch: \\"main\\""),
                        ],
                        targets: [.target(name: "Pair", dependencies: [.product(name: "Either", package: "either")])]
                    )
                    """
                let early = try Rule.Application.Tag.Release("0.1.0").manifest(main)
                #expect(
                    early == """
                        let package = Package(
                            name: "pair",
                            dependencies: [
                                .package(url: "https://github.com/rule-codes/either", .upToNextMinor(from: "0.1.0")),
                                .package(url: "https://github.com/rule-codes/text.git", .upToNextMinor(from: "0.1.0"), traits: ["Byte"]),
                                .package(
                                    url: "https://github.com/rule-codes/standard-library-extensions",
                                    .upToNextMinor(from: "0.1.0")
                                ),
                                .package(url: "https://github.com/swiftlang/swift-syntax.git", "604.0.0"..<"605.0.0"),
                                .package(url: "https://github.com/apple/swift-log", branch: "main"),
                                .package(url: "https://github.com/rule-codes/json", from: "0.1.0"),
                                .package(path: "../branch: \\"main\\""),
                            ],
                            targets: [.target(name: "Pair", dependencies: [.product(name: "Either", package: "either")])]
                        )
                        """
                )
                #expect(!early.contains(#"rule-codes/either", branch"#))
                let later = try Rule.Application.Tag.Release("1.2.0").manifest(main)
                #expect(later.contains(#".package(url: "https://github.com/rule-codes/either", from: "1.2.0"),"#))
                #expect(try Rule.Application.Tag.Release("0.1.0").manifest(early) == early)
                #expect(throws: Rule.Error.self) { try Rule.Application.Tag.Release("v1") }
                #expect(throws: Rule.Error.self) { try Rule.Application.Tag.Release("1.0") }
            }

            @Test
            func `a snapshot pins each row at the commit its linux sweep built and holds back a row that fails allocations`() throws {
                let checks =
                    #"{"checks":["#
                    + #"{"repository":"rule-codes/either","head":"1111111111111111111111111111111111111111","kind":"linux","state":"green","detail":"its tests pass"},"#
                    + #"{"repository":"rule-codes/either","head":"1111111111111111111111111111111111111111","kind":"allocations","state":"empty","detail":""},"#
                    + #"{"repository":"rule-codes/either","head":"9999999999999999999999999999999999999999","kind":"macos","state":"green","detail":""},"#
                    + #"{"repository":"rule-codes/pair","head":"2222222222222222222222222222222222222222","kind":"linux","state":"green","detail":""},"#
                    + #"{"repository":"rule-codes/pair","head":"2222222222222222222222222222222222222222","kind":"allocations","state":"red","detail":"3 over"},"#
                    + #"{"repository":"rule-codes/json","head":"3333333333333333333333333333333333333333","kind":"linux","state":"green","detail":""},"#
                    + #"{"repository":"rule-codes/json","head":"5555555555555555555555555555555555555555","kind":"allocations","state":"green","detail":""}"#
                    + "]}"
                let swept = try Rule.Application.Tag.Swept(checks)
                #expect(swept.head(of: "either") == Self.either)
                #expect(swept.head(of: "testing") == nil)
                #expect(swept.reasons("either", at: Self.either).isEmpty)
                #expect(swept.reasons("pair", at: Self.pair) == ["allocations: red: 3 over"])
                #expect(swept.reasons("json", at: Self.json) == ["allocations: it read 5555555, not this commit"])
                #expect(swept.reasons("testing", at: Self.testing) == ["no linux sweep built it", "allocations: no check"])

                let snapshot = Self.snapshot.map { Rule.Application.Tag.Pin(name: $0.name, sha: $0.sha) }
                let reasons = Swift.Dictionary(uniqueKeysWithValues: snapshot.map { ($0.name, swept.reasons($0.name, at: $0.sha)) })
                let table = Rule.Application.Tag.Table(version: "0.1.0", snapshot: snapshot, takes: Self.takes, reasons: reasons)
                #expect(table.rows.filter(\.may).map(\.pin.name) == ["either"])
                #expect(table.rows[2].line("0.1.0") == "pair \(Self.pair) closed, may not be tagged: allocations: red: 3 over")

                let command = try Command.parse(
                    Rule.Application.Tag.self,
                    from: ["--version", "0.1.0", "--sweep", "--checks", "checks.json", "json"],
                    initial: .init()
                )
                #expect(command.sweep)
                #expect(command.checks == "checks.json")
            }

            @Test
            func `tag takes a version and a set, and refuses a name that is no tag or no repository`() throws {
                let command = try Command.parse(
                    Rule.Application.Tag.self,
                    from: ["--version", "0.1.0", "--ready", "ready.json", "--closed", "either", "pair"],
                    initial: .init()
                )
                #expect(command.version == "0.1.0")
                #expect(command.repositories == ["either", "pair"])
                #expect(command.ready == "ready.json")
                #expect(command.closed)
                #expect(try Rule.Application.Tag.reference("0.1.0").description == "refs/tags/0.1.0")
                #expect(throws: Rule.Error.self) { try Rule.Application.Tag.reference("") }
                #expect(throws: Rule.Error.self) { try Rule.Application.Tag.reference("a b") }
                #expect(throws: Rule.Error.self) { try Rule.Application.Tag.names(["either", "either"]) }
                #expect(throws: Rule.Error.self) { try Rule.Application.Tag.names(["rule-codes/either"]) }
            }

            @Test
            func `tag refuses --push as an unknown option`() throws {
                let error = #expect(throws: (any Swift.Error).self) {
                    try Command.parse(Rule.Application.Tag.self, from: ["--version", "0.1.0", "--push", "either"], initial: .init())
                }
                let refusal = "\(try #require(error))"
                #expect(refusal.contains("push"), "\(refusal)")
                #expect(refusal.lowercased().contains("unknown"), "\(refusal)")
            }
        }
    }
#endif
