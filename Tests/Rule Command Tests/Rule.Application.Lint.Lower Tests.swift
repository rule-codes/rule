#if Command
    import File_System
    import Git
    import Git_Client
    import Rule
    import Rule_Compare
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Lint.Lower {
        @Suite struct Test {
            typealias Fixture = Rule.Application.Lint.Comparison.Test.Fixture

            static let added = """
                func reversedLabels(of name: String) -> [String] {
                    let labels = name.split(separator: ".")
                    let reversed = labels.reversed()
                    return reversed.map(String.init)
                }
                """

            static let resolved = """
                {"pins":[{"location":"https://github.com/rule-codes/a","state":{"revision":"a69ba08e8cd276f2b8f7c8f0eb879b8e82dcb2ac"}}]}
                """

            static func answer(_ location: String) throws(Rule.Error) -> String {
                """
                {"matches":[{"repository":"rule-codes/a","module":"A","kind":"method","name":"Name.reversedLabels()",\
                "declaration":"func reversedLabels() -> [String]","depth":1,"head":"a69ba08e8cd276f2b8f7c8f0eb879b8e82dcb2ac"},\
                {"repository":"rule-codes/untaken","module":"U","kind":"method","name":"U.reversedLabels()",\
                "declaration":"func reversedLabels() -> [String]","depth":0,"head":"a69ba08e8cd276f2b8f7c8f0eb879b8e82dcb2ac"}],"left":0}
                """
            }

            static func fixture() throws -> Fixture {
                let fixture = try Fixture()
                let sources = File.Path("\(fixture.checkout)/Sources/A")
                try File.Directory(sources).create.recursive()
                try Fixture.write(added, to: "Sources/A/Added.swift", in: fixture.checkout)
                try Fixture.commit("add", at: fixture.checkout)
                return fixture
            }

            @Test(.timeLimit(.minutes(1))) func `a committed function is noted with the candidate of a package taken`() async throws {
                let fixture = try Self.fixture()
                defer { try? fixture.root.delete.recursive() }
                try Fixture.write(Self.resolved, to: "Package.resolved", in: fixture.checkout)
                let lower = await Rule.Application.Lint.Lower.measure(
                    at: fixture.checkout,
                    git: Git.Client(),
                    fetch: Self.answer
                )
                #expect(lower.said == [])
                #expect(
                    lower.notes == [
                        "Sources/A/Added.swift:1:1: note: [compare with] reversedLabels(of:): compare with "
                            + "Name.reversedLabels() in rule-codes/a (module A): `func reversedLabels() -> [String]`. "
                            + "Would one call to it leave nothing of this body?"
                    ]
                )
            }

            @Test(.timeLimit(.minutes(1))) func `census is not asked about a function that a generator wrote`() async throws {
                let fixture = try Fixture()
                defer { try? fixture.root.delete.recursive() }
                try File.Directory(File.Path("\(fixture.checkout)/Sources/A/Generated")).create.recursive()
                try Fixture.write(Self.added, to: "Sources/A/Generated/A.Types.1.swift", in: fixture.checkout)
                try Fixture.commit("add", at: fixture.checkout)
                try Fixture.write(Self.resolved, to: "Package.resolved", in: fixture.checkout)
                let lower = await Rule.Application.Lint.Lower.measure(
                    at: fixture.checkout,
                    git: Git.Client(),
                    fetch: { (_: String) throws(Rule.Error) -> String in throw .unmeasured("census was asked") }
                )
                #expect(lower == Rule.Application.Lint.Lower())
            }

            @Test(.timeLimit(.minutes(1))) func `a census that does not answer is one line and no note`() async throws {
                let fixture = try Self.fixture()
                defer { try? fixture.root.delete.recursive() }
                try Fixture.write(Self.resolved, to: "Package.resolved", in: fixture.checkout)
                let lower = await Rule.Application.Lint.Lower.measure(
                    at: fixture.checkout,
                    git: Git.Client(),
                    fetch: { (_: String) throws(Rule.Error) -> String in throw .unmeasured("census did not answer") }
                )
                #expect(lower.notes == [])
                #expect(lower.said.count == 1)
            }
        }
    }
#endif
