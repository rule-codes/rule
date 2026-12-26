#if Command
    import Cardinal
    import Command
    import File_System
    import Git
    import Git_Client
    import Guidance
    import JSON
    import Rule
    import Rule_Checkout
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Context {
        @Suite struct Test {
            static let answer = Guidance.Answer(
                parts: [
                    .init(id: "rule-codes-sql", text: "Write one statement per question.\n", facts: ["depends on sql", "writes source"]),
                    .init(id: "rule-codes-architecture/references/order", text: "Work top to bottom.", facts: []),
                ],
                past: Cardinal(2)
            )

            static func stand(in root: Swift.String) throws -> Swift.String {
                let bytes = Self.answer.json.serialize(as: [Swift.UInt8].self)
                let text = "{\"release\":\"2026.12.20\"," + Swift.String(decoding: bytes.dropFirst(), as: Swift.UTF8.self)
                try Rule.Application.Rename.write(text, to: Rule.Application.Compose.path("\(root)/guidance.json"))
                return "file://\(root)/guidance.json"
            }

            typealias Fixture = Rule.Application.Lint.Comparison.Test.Fixture

            static let root = """
                let package = Package(name: "kit", dependencies: [
                    .package(url: "https://github.com/rule-codes/sql", branch: "main"),
                    .package(url: "https://github.com/rule-codes/json.git", branch: "main"),
                ], targets: [.target(name: "Kit"), .testTarget(name: "Kit Tests")])
                """

            static let leaf = """
                let package = Package(name: "leaf", dependencies: [
                    .package(url: "https://github.com/rule-codes/html", branch: "main"),
                ], targets: [.target(name: "Leaf")])
                """

            static let both = ["Package.swift": root, "Leaf/Package.swift": leaf, "Tests/Kit Tests/Fixtures/Package.swift": leaf]

            static func checkout(manifests: [Swift.String: Swift.String]) throws -> Fixture {
                let fixture = try Fixture()
                for folder in ["Sources/Kit", "Leaf/Sources/Leaf", "Tests/Kit Tests/Fixtures", "guestbook-app"] {
                    for place in [fixture.upstream, fixture.checkout] {
                        try File.Directory(File.Path("\(place)/\(folder)")).create.recursive()
                    }
                }
                for (path, text) in manifests { try Fixture.write(text, to: path, in: fixture.upstream) }
                try Fixture.commit("manifests", at: fixture.upstream)
                try Fixture.run(["pull", "--quiet"], at: fixture.checkout)
                try Fixture.run(["remote", "set-url", "origin", "https://github.com/rule-codes/kit.git"], at: fixture.checkout)
                return fixture
            }

            static func work(
                at folder: Swift.String? = nil,
                in fixture: Fixture,
                paths: [Swift.String] = [],
                targets: [Swift.String] = [],
                kinds: [Swift.String] = []
            ) throws -> (place: Rule.Application.Context.Place, work: Rule.Application.Context.Work) {
                let directory = folder.map { File.Path("\(fixture.checkout)/\($0)") } ?? fixture.checkout
                let place = try Rule.Application.Context.Place(at: directory, paths: paths)
                let work = try Rule.Application.Context.Work(targets: targets, kinds: kinds, place: place, among: ["Kit", "Kit Tests"])
                return (place, work)
            }

            @Test func `the checkout holds origin's repository, the manifest's dependencies and the stated targets and kinds`() throws {
                let fixture = try Self.checkout(manifests: Self.both)
                defer { try? fixture.root.delete.recursive() }
                let (place, work) = try Self.work(in: fixture, targets: ["Kit"], kinds: ["test", "source"])
                #expect(Rule.Application.Context.line(of: place) == "Context of rule-codes/kit, the package at the top of the checkout.")
                #expect(work.line == "Work, as stated: target Kit; kind source, test.")
                #expect(
                    Rule.Application.Context.checkout(of: place, work: work)
                        == Rule.Checkout(
                            repository: .init(owner: "rule-codes", name: "kit"),
                            dependencies: ["json", "sql"],
                            targets: ["Kit"],
                            kinds: [.source, .test],
                            leaf: .root,
                            store: true,
                            facts: [.init(name: "Kit")]
                        )
                )
                #expect(
                    Rule.Application.Context.stated(by: Rule.Application.Context.checkout(of: place, work: work))
                        == ["The manifest says: leaf root; the package has a store.", "Target Kit: own packages none; reach none."]
                )
                #expect(throws: Rule.Error.self) { try Self.work(in: fixture, kinds: ["readme"]) }
            }

            @Test func `a folder of a nested package gives that package and its dependencies`() throws {
                let fixture = try Self.checkout(manifests: Self.both)
                defer { try? fixture.root.delete.recursive() }
                let (place, work) = try Self.work(at: "Leaf/Sources/Leaf", in: fixture)
                #expect(place.folder == "Leaf")
                #expect(place.packages == [".", "Leaf"])
                let checkout = Rule.Application.Context.checkout(of: place, work: work)
                #expect(checkout.dependencies == ["html"])
                #expect(checkout.folder?.description == "Leaf")
                #expect(try Self.work(at: "Sources/Kit", in: fixture).place.folder?.isEmpty == true)
            }

            @Test func `the query names the folder of a nested package, and none for the package at the top`() throws {
                let fixture = try Self.checkout(manifests: ["Package.swift": Self.root, "guestbook-app/Package.swift": Self.leaf])
                defer { try? fixture.root.delete.recursive() }
                try Fixture.run(["remote", "set-url", "origin", "https://github.com/rule-works/guestbook.git"], at: fixture.checkout)
                func query(_ path: Swift.String) throws -> Swift.String {
                    let (place, work) = try Self.work(in: fixture, paths: [path])
                    return Rule.Application.Context.checkout(of: place, work: work).query
                }
                let nested = try query("guestbook-app/Sources/Guestbook App/Guestbook.Launch.swift")
                #expect(nested.hasPrefix("repository=rule-works/guestbook&folder=guestbook-app&"))
                #expect(try !query("Sources/Guestbook/Guestbook.swift").contains("folder="))
            }

            @Test func `the paths give the package, the targets and the kinds, whether the files exist or not`() throws {
                let fixture = try Self.checkout(manifests: Self.both)
                defer { try? fixture.root.delete.recursive() }
                let (place, work) = try Self.work(in: fixture, paths: ["Leaf/Sources/Leaf/New.swift", "Leaf/Tests/Leaf Tests/New Tests.swift"])
                #expect(place.folder == "Leaf")
                #expect(work.targets == ["Leaf", "Leaf Tests"])
                #expect(work.kinds == [.source, .test])
                let inner = try Self.work(at: "Leaf/Sources", in: fixture, paths: ["../Package.swift", "Leaf"])
                #expect(inner.place.folder == "Leaf")
                #expect(inner.work.targets == ["Leaf"])
                #expect(inner.work.kinds == [.manifest, .source])
                let below = try Self.work(in: fixture, paths: ["Tests/Kit Tests/Fixtures/A.swift"])
                #expect(below.place.folder?.isEmpty == true)
                #expect(below.work.targets == ["Kit Tests"])
                #expect(throws: Rule.Error.self) { try Self.work(in: fixture, paths: ["Sources/Kit/A.swift", "Leaf/Package.swift"]) }
                #expect(throws: Rule.Error.self) { try Self.work(in: fixture, paths: ["../elsewhere.swift"]) }
            }

            @Test func `without a statement the changed files of the package are the work`() throws {
                let fixture = try Self.checkout(manifests: Self.both)
                defer { try? fixture.root.delete.recursive() }
                try Fixture.write("let new = 1\n", to: "Leaf/Sources/Leaf/New.swift", in: fixture.checkout)
                let root = try Self.work(in: fixture).work
                #expect(root.kinds.isEmpty)
                #expect(root.line.contains("nothing stated, and the only changed Swift files are in other packages: Leaf"))
                let leaf = try Self.work(at: "Leaf", in: fixture).work
                #expect(leaf.targets == ["Leaf"])
                #expect(leaf.kinds == [.source])
                #expect(
                    leaf.line
                        == "Work, read from the 1 Swift file that differs from where the branch left origin/main: target Leaf; kind source."
                )
            }

            @Test func `with nothing stated and nothing changed it is every kind, and the targets are named`() throws {
                let fixture = try Self.checkout(manifests: Self.both)
                defer { try? fixture.root.delete.recursive() }
                let work = try Self.work(in: fixture).work
                #expect(work.targets.isEmpty)
                #expect(work.kinds.isEmpty)
                #expect(work.line.hasPrefix("Work: nothing stated, and no Swift file differs"))
                #expect(work.line.contains("this is for every kind of file"))
                #expect(work.line.hasSuffix("Targets: Kit, Kit Tests."))
            }

            @Test func `a checkout without a package at this place names the folders that hold one`() async throws {
                let fixture = try Self.checkout(manifests: ["Leaf/Package.swift": Self.leaf])
                defer { try? fixture.root.delete.recursive() }
                let address = try Self.stand(in: "\(fixture.root.path)")
                let answer = try await Rule.Application.Context().answer(at: fixture.checkout, asking: address)
                #expect(answer.code == 0)
                #expect(answer.text.hasPrefix("Context of rule-codes/kit, with no package: "))
                #expect(answer.text.contains("no dependencies are stated. Folders that hold one: Leaf."))
                #expect(answer.text.contains("## rule-codes-sql"))
                #expect(answer.text.contains("# Lint rules\n\nLint judges a package, and there is none here. Run this command in one of these folders"))
            }

            @Test func `a silent host is said first in its part, the lint rules still follow, and the exit status is 1`() async throws {
                let fixture = try Self.checkout(manifests: ["Leaf/Package.swift": Self.leaf])
                defer { try? fixture.root.delete.recursive() }
                let answer = try await Rule.Application.Context().answer(at: fixture.checkout, asking: "file://\(fixture.root.path)/none.json")
                #expect(answer.code == 1)
                #expect(answer.text.contains("# Judgement texts\n\nno guidance was received: "))
                #expect(answer.text.contains("# Lint rules\n\nLint judges a package"))
            }

            @Test func `past the bound the rules are counted and the command that prints them is named`() {
                let listing = Rule.Application.Context.Listing(
                    listed: "bundle rule: 2 of 2 rules\n\n== 1 rules written\n\na (error): A.\n\n== 1 rules\n\nb (warning): B.\n",
                    notes: ["a note"]
                )
                #expect(listing.rules == 2)
                let again = Rule.Application.Context(paths: ["Sources/A b/C.swift"], targets: ["It's"], kinds: ["source"]).again
                #expect(again == #"rule codes context --part rules --target 'It'\''s' --kind 'source' 'Sources/A b/C.swift'"#)
                func composed(_ bound: Swift.Int) -> (text: Swift.String, code: Swift.Int32) {
                    Rule.Application.Context.composed(head: "head\n", texts: .success("texts\n"), rules: .success(listing), bound: bound, again: again)
                }
                let whole = composed(.max)
                #expect(whole.text.contains("a note\n\nbundle rule: 2 of 2 rules"))
                #expect(composed(whole.text.count).text == whole.text)
                let counted = composed(whole.text.dropLast().count)
                #expect(counted.code == 0)
                #expect(counted.text.hasPrefix("head\n\n# Judgement texts\n\ntexts\n"))
                #expect(counted.text.contains("Not printed: 2 rules in "))
                #expect(counted.text.contains(again))
                #expect(!counted.text.contains("a (error)"))
            }

            @Test func `the command takes paths, targets, kinds and a part`() throws {
                let command = try Command.parse(
                    Rule.Application.CLI.self,
                    from: ["context", "Sources/A/B.swift", "--target", "A", "--kind", "source", "--part", "rules"],
                    initial: .lint(.init())
                )
                guard case .context(let context) = command else {
                    Issue.record("rule codes context parsed as another verb")
                    return
                }
                #expect(context.paths == ["Sources/A/B.swift"])
                #expect(context.targets == ["A"])
                #expect(context.kinds == ["source"])
                #expect(try Rule.Application.Context.Part.stated(context.part) == .rules)
                #expect(throws: Rule.Error.self) { try Rule.Application.Context.Part.stated("lint") }
            }

            @Test func `an answer from the address prints as markdown, each part under its id with its reason`() throws {
                let root = "/tmp/rule-context-answer-\(Swift.UInt.random(in: 0...Swift.UInt.max))"
                defer { Rule.Application.Sweep.remove(root) }
                try Rule.Application.Allocations.create(root)
                let address = try Self.stand(in: root)
                let repository = Rule.Repository.Slug(owner: "rule-codes", name: "kit")
                let checkout = Rule.Checkout(repository: repository, dependencies: ["sql"], kinds: [.source])
                let text = try Rule.Application.Context.asked(address, checkout: checkout)
                #expect(
                    try Rule.Application.Context.markdown(text, repository: repository)
                        == """
                        Guidance of release 2026.12.20 for rule-codes/kit.
                        Facts that fit: depends on sql, writes source.

                        ## rule-codes-sql

                        Fits because: depends on sql, writes source.

                        Write one statement per question.

                        ## rule-codes-architecture/references/order

                        Fits: always.

                        Work top to bottom.

                        ## Not sent

                        2 parts that fit: past the bound of bytes of one answer.

                        """
                )
            }

            @Test func `parts the answer could not judge are named, never counted as none`() throws {
                let text = #"{"release":"2026.12.22","class":null,"unknown":["rule-codes-architecture","rule-codes-forks"],"parts":[],"past":0}"#
                let markdown = try Rule.Application.Context.markdown(text, repository: .init(owner: "rule-works", name: "kit"))
                #expect(markdown.contains("## Not judged"))
                #expect(markdown.contains("The public census states no class for rule-works/kit"))
                #expect(markdown.contains("rule-codes-architecture, rule-codes-forks"))
            }

            @Test func `a part that was not judged names the classes that would make it fit`() throws {
                let text = #"{"release":"r","unknown":[{"id":"rule-codes-forks","classes":["fork"]},{"id":"R11","classes":["statute","film"]}],"parts":[],"past":0}"#
                let markdown = try Rule.Application.Context.markdown(text, repository: .init(owner: "rule-works", name: "kit"))
                #expect(markdown.contains("rule-codes-forks (fits a repository of class fork), R11 (fits a repository of class statute or film)"))
            }

            @Test func `an address that does not answer fails, and says no guidance was received`() {
                let checkout = Rule.Checkout(repository: .init(owner: "rule-codes", name: "kit"))
                let address = "file:///tmp/rule-context-none-\(Swift.UInt.random(in: 0...Swift.UInt.max))/guidance.json"
                #expect {
                    try Rule.Application.Context.asked(address, checkout: checkout)
                } throws: { error in
                    "\(error)".hasPrefix("no guidance was received: ")
                }
            }

            @Test func `a reply that is not an answer says no guidance was received`() {
                #expect {
                    try Rule.Application.Context.markdown("<html>", repository: .init(owner: "a", name: "b"))
                } throws: { error in
                    "\(error)".hasPrefix("no guidance was received")
                }
            }
        }
    }
#endif
