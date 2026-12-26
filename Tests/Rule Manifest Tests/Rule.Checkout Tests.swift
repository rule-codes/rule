#if Manifest
    import File_System
    import Git
    import Rule
    import Rule_Checkout
    import Testing

    @testable import Rule_Manifest

    extension Rule.Checkout {
        @Suite struct Reading {
            struct Stand: ~Copyable {
                let top: File.Path

                init(_ manifests: [Swift.String: Swift.String], folders: [Swift.String] = []) throws {
                    let top = File.Path(stringLiteral: "/tmp/rule-manifest-\(Swift.UInt.random(in: 0...Swift.UInt.max))")
                    for folder in folders + manifests.keys.filter({ !$0.isEmpty }) {
                        try File.Directory(top / File.Path(stringLiteral: folder)).create.recursive()
                    }
                    try File.Directory(top).create.recursive()
                    for (folder, fixture) in manifests {
                        let directory = folder.isEmpty ? top : top / File.Path(stringLiteral: folder)
                        try File(directory / "Package.swift").write.atomic(contentsOf: try Self.fixture(fixture))
                    }
                    self.top = top
                }

                static func fixture(_ name: Swift.String) throws -> [Byte] {
                    var parts = #filePath.split(separator: "/", omittingEmptySubsequences: false)
                    parts.removeLast()
                    let path = parts.joined(separator: "/") + "/Fixtures/\(name).swift.fixture"
                    return try File(File.Path(stringLiteral: path)).read.bytes()
                }

                deinit {
                    do { try File.Directory(top).delete.recursive() } catch {}
                }

                func checkout(_ targets: [Swift.String], folder: Swift.String? = nil) -> Rule.Checkout {
                    Rule.Checkout(
                        reading: top,
                        repository: .init(owner: "rule-works", name: "guestbook"),
                        folder: folder.flatMap { Git.Path(rawValue: $0) },
                        targets: targets,
                        kinds: [.source]
                    )
                }
            }

            static func guestbook() throws -> Stand {
                try Stand(
                    ["": "guestbook", "guestbook-app": "guestbook-app", "guestbook-server": "guestbook-server"],
                    folders: ["guestbook-app/Guestbook.xcodeproj"]
                )
            }

            @Test func `a store target of a product names sql itself, and its package has a store`() throws {
                let stand = try Self.guestbook()
                let checkout = stand.checkout(["Guestbook Store", "Guestbook MCP", "Guestbook Store Tests"])
                #expect(checkout.leaf == .root)
                #expect(!checkout.inferred)
                #expect(checkout.store)
                let facts = Swift.Dictionary(uniqueKeysWithValues: checkout.facts.map { ($0.name, $0) })
                #expect(facts["Guestbook Store"]?.own == ["iso-9075-3", "sql"])
                #expect(facts["Guestbook MCP"]?.own.contains("sql") == false)
                #expect(facts["Guestbook MCP"]?.reach.contains("sql") == false)
                #expect(facts["Guestbook Store"]?.tested == nil)
                #expect(facts["Guestbook Store Tests"]?.tested == "Guestbook Store")
            }

            @Test func `a test target comes with the facts of the target it tests`() throws {
                let stand = try Self.guestbook()
                let checkout = stand.checkout(["Guestbook Store Tests"])
                #expect(checkout.targets == ["Guestbook Store Tests"])
                #expect(checkout.facts.map(\.name) == ["Guestbook Store", "Guestbook Store Tests"])
                #expect(checkout.facts.first?.own == ["iso-9075-3", "sql"])
            }

            @Test func `the app leaf of a product reaches the store through the root it names by path`() throws {
                let stand = try Self.guestbook()
                let checkout = stand.checkout(["Guestbook App"], folder: "guestbook-app")
                #expect(checkout.leaf == .app)
                #expect(!checkout.inferred)
                #expect(checkout.store)
                let facts = try #require(checkout.facts.first)
                #expect(facts.own.contains("sqlite"))
                #expect(facts.own.contains("feature"))
                #expect(!facts.own.contains("sql"))
                #expect(facts.reach.contains("sql"))
            }

            @Test func `the server leaf of a product is another leaf`() throws {
                let stand = try Self.guestbook()
                let checkout = stand.checkout(["Guestbook Server"], folder: "guestbook-server")
                #expect(checkout.leaf == .other)
                #expect(!checkout.inferred)
                #expect(checkout.store)
            }

            @Test func `an app folder without an Xcode project is an app leaf by its name, and says so`() throws {
                let stand = try Stand(["": "guestbook", "guestbook-app": "guestbook-app"])
                let checkout = stand.checkout(["Guestbook App"], folder: "guestbook-app")
                #expect(checkout.leaf == .app)
                #expect(checkout.inferred)
                #expect(checkout.query.contains("&inferred=true"))
            }

            @Test func `a folder with no manifest states only what its name says`() throws {
                let stand = try Stand([:], folders: ["x-film", "x"])
                let film = stand.checkout(["X"], folder: "x-film")
                #expect(film.leaf == .film)
                #expect(film.inferred)
                #expect(film.facts.isEmpty)
                #expect(stand.checkout(["X"], folder: "x").leaf == nil)
                #expect(stand.checkout(["X"]).leaf == nil)
            }

            @Test(arguments: [
                ("array", "Array", "index"),
                ("sql", "SQL", "standard-library-extensions"),
                ("postgresql", "PostgreSQL", "sql"),
                ("pointfreeco-swift-dependencies", "Dependencies", "dependency"),
            ])
            func `a library or a fork states its own packages`(manifest: Swift.String, target: Swift.String, own: Swift.String) throws {
                let stand = try Stand(["": manifest])
                let checkout = stand.checkout([target])
                let facts = try #require(checkout.facts.first)
                #expect(checkout.leaf == .root)
                #expect(facts.own.contains(own), "\(facts.own)")
                #expect(checkout.store == (manifest == "postgresql"))
            }

            @Test func `a fork counts the edges that stand behind a trait`() throws {
                let stand = try Stand(["": "pointfreeco-swift-dependencies"])
                let facts = try #require(stand.checkout(["Dependencies"]).facts.first)
                #expect(facts.own.contains("pointfreeco-swift-clocks"))
                #expect(facts.own.contains("time"))
            }

            @Test func `the query of a read checkout reads back as the same checkout`() throws {
                let stand = try Self.guestbook()
                let checkout = stand.checkout(["Guestbook App", "Guestbook App Tests"], folder: "guestbook-app")
                #expect(try Rule.Checkout(query: checkout.query) == checkout)
                #expect(try Rule.Checkout(query: checkout.bare.query) == checkout.bare)
                #expect(checkout.bare.leaf == nil)
                #expect(!checkout.bare.query.contains("leaf="))
            }
        }
    }
#endif
