#if Command
    import Command
    import File_System
    import Git
    import Rule
    import Rule_CI_Validation
    import Rule_Readme
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Readme {
        @Suite struct Test {
            @Test(arguments: Rule.CI.Validation.Readme.Family.allCases)
            func `the help names each family the check knows, with its meaning and how to choose it`(
                _ family: Rule.CI.Validation.Readme.Family
            ) throws {
                let help = Rule.Application.Readme.configuration.discussion
                #expect(help.contains("\n\(family): \(family.meaning). \(family.choice)"))
            }

            @Test func `an interface record is stale when Sources or Package.swift changed since its commit`() throws {
                typealias Fixture = Rule.Application.Lint.Comparison.Test.Fixture
                let fixture = try Fixture()
                let folder = "\(fixture.checkout)"
                func stale() throws -> Swift.Bool {
                    try Rule.Application.Readme.stale(.init(sha: fixture.base, modules: []), in: folder)
                }
                #expect(try !stale())
                try Fixture.write("# kept\n", to: "README.md", in: fixture.checkout)
                try Fixture.commit("readme", at: fixture.checkout)
                #expect(try !stale())
                try Fixture.write("// a manifest\n", to: "Package.swift", in: fixture.checkout)
                try Fixture.commit("manifest", at: fixture.checkout)
                #expect(try stale())
                #expect(try !Rule.Application.Readme.stale(nil, in: folder))
                #expect(throws: Rule::Rule.Error.self) {
                    try Rule.Application.Readme.stale(.init(sha: Git.Object.ID(rawValue: Swift.String(repeating: "1", count: 40)), modules: []), in: folder)
                }
            }

            @Test func `the families are the letters and the exemption that the inventory may state`() {
                #expect(Rule.CI.Validation.Readme.Family.allCases.map(\.description) == ["A", "C", "E", "F", "G", "vendored-upstream"])
            }
        }
    }
#endif
