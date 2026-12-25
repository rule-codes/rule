#if Command
    import JSON
    import Rule
    import Testing

    @testable import Rule_Fork

    @Suite struct `Rule.Fork.Oracle.Adopted Tests` {
        @Test func `a target keeps what its tests need and leaves what the original has not`() throws {
            let dump = try JSON.parse(Self.dump)
            let adopted = Rule.Fork.Oracle.Adopted(dump: dump, named: ["ATests"], beside: ["A"], on: "macos")
            #expect(
                adopted.text == """

                    package.targets += [
                        .testTarget(name: "ATests", dependencies: [.target(name: "A"), .target(name: "A")], path: "Tests", exclude: ["Own"], sources: ["Unit"], resources: [.copy("r.txt")], cSettings: [.headerSearchPath("Header"), .define("X", to: "1")], linkerSettings: [.linkedFramework("Security")]),
                    ]

                    """
            )
        }

        @Test func `a setting and a dependency of another platform are left out`() throws {
            let dump = try JSON.parse(Self.dump)
            let adopted = Rule.Fork.Oracle.Adopted(dump: dump, named: ["ATests"], beside: ["A"], on: "linux")
            #expect(
                adopted.text == """

                    package.targets += [
                        .testTarget(name: "ATests", dependencies: [.target(name: "A")], path: "Tests", exclude: ["Own"], sources: ["Unit"], resources: [.copy("r.txt")], cSettings: [.headerSearchPath("Header")]),
                    ]

                    """
            )
        }

        @Test func `no target of the original's tests adds nothing to its manifest`() throws {
            #expect(Rule.Fork.Oracle.Adopted(dump: try JSON.parse(Self.dump), named: ["A"], beside: ["A"], on: "macos").text.isEmpty)
        }

        static let dump = """
            {"targets":[
              {"name":"A","type":"regular","dependencies":[],"exclude":[],"resources":[],"settings":[]},
              {"name":"ATests","type":"test","path":"Tests","exclude":["Own"],"sources":["Unit"],
               "dependencies":[{"byName":["A",null]},{"target":["A",{"platformNames":["macos"]}]},{"target":["B",null]},{"product":["Keychain","keychain",null,null]}],
               "resources":[{"path":"r.txt","rule":{"copy":{}}}],
               "settings":[
                 {"tool":"c","kind":{"headerSearchPath":{"_0":"Header"}}},
                 {"tool":"c","kind":{"define":{"_0":"X=1"}},"condition":{"platformNames":["macos"],"config":"debug"}},
                 {"tool":"c","kind":{"define":{"_0":"Y"}},"condition":{"platformNames":[],"config":"release"}},
                 {"tool":"swift","kind":{"enableUpcomingFeature":{"_0":"ExistentialAny"}}},
                 {"tool":"linker","kind":{"linkedFramework":{"_0":"Security"}},"condition":{"platformNames":["macos"]}}]},
              {"name":"Own","type":"test","dependencies":[{"byName":["A",null]}],"exclude":[],"resources":[],"settings":[]}
            ]}
            """
    }
#endif
