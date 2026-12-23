#if Command
    import Rule
    import Testing

    @testable import Rule_Composition

    extension `Rule.Composition Tests` {
        @Suite struct Weight {}
    }

    extension `Rule.Composition Tests`.Weight {
        static func process(_ module: Swift.String, user: Swift.String, sys: Swift.String) -> Swift.String {
            let name = "time.swift-frontend.\(module)-all-arm64_apple_macos12.0--Onone"
            return """
                {
                \t"Frontend.WallClockMicroseconds": 74568,
                \t"time.swift.Type checking.user": 9.0e+00,
                \t"\(name).wall": 7.4568033218383789e+01,
                \t"\(name).user": \(user),
                \t"\(name).sys": \(sys)
                }
                """
        }

        @Test func `the user and system time of a module's processes add up`() {
            let weights = Rule.Composition.Weight.all(in: [
                Self.process("Lens", user: "4.5008000000000048e-02", sys: "1.0e-02"),
                Self.process("Lens", user: "1.0", sys: "0.5"),
                Self.process("Lens_Tests", user: "2.0e-01", sys: "0"),
                "not a file of statistics",
            ])
            #expect(weights == [.init(module: "Lens", milliseconds: 1555), .init(module: "Lens_Tests", milliseconds: 200)])
        }

        @Test func `a member has the weights of its own modules`() throws {
            let member = `Rule.Composition Tests`.optics()
            let composition = try Rule.Composition([member])
            let weights = ["Lens", "Lens_Macro", "lens_tool", "Prism"].map { ($0, Rule.Composition.Weight(module: $0, milliseconds: 1)) }
            #expect(composition.weights(of: member, among: Dictionary(uniqueKeysWithValues: weights)).map(\.module) == ["Lens", "Lens_Macro", "lens_tool"])
        }
    }
#endif
