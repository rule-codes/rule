#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Scope
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `unimported product Tests` {
            @Suite struct Integration {}
            @Suite struct Unit {}
        }
    }

    extension `Lint.Rule Tests`.`unimported product Tests` {
        static func findings(source: Swift::String, caller: Swift::String = "") throws -> Swift::Int {
            let folder = try Lint.Source.Fixture.temporary(prefix: "unimported-product-tests-")
            defer { Lint.Source.Fixture.remove(folder) }
            let manifest =
                "let package = Package(name: \"owner\", dependencies: ["
                + ".package(url: \"https://github.com/rule-codes/time\", branch: \"main\")], targets: ["
                + ".target(name: \"Owner\", dependencies: [.product(name: \"Time\", package: \"time\")])])"
            let dependency =
                "let package = Package(name: \"time\", products: [.library(name: \"Time\", targets: [\"Time\"])], "
                + "targets: [.target(name: \"Time\"), .target(name: \"Time Caller\")])"
            let checkout = folder + "/.build/checkouts/time"
            try Lint.Source.Fixture.write(manifest, to: folder + "/Package.swift")
            try Lint.Source.Fixture.write("public enum Owner {}", to: folder + "/Sources/Owner/Owner.swift")
            try Lint.Source.Fixture.write(dependency, to: checkout + "/Package.swift")
            try Lint.Source.Fixture.write(source, to: checkout + "/Sources/Time/Time.swift")
            try Lint.Source.Fixture.write(caller, to: checkout + "/Sources/Time Caller/Caller.swift")
            let parsed = Lint.Source.parsed(
                from: manifest,
                file: Lint.Source.Name(folder + "/Package.swift"),
                path: Path::Path(stringLiteral: "Package.swift")
            )
            return Lint.Rule.`unimported product`.observe(parsed, .warning).findings.count
        }
    }

    extension `Lint.Rule Tests`.`unimported product Tests`.Unit {
        @Test
        func `a product no source imports is found`() throws {
            let count = try `Lint.Rule Tests`.`unimported product Tests`.findings(source: "public struct Time {}")
            #expect(count == 1)
        }

        @Test
        func `a module that gives a function a fixed symbol name is linked without an import`() throws {
            let count = try `Lint.Rule Tests`.`unimported product Tests`.findings(source: "@c(time_now) func now() {}")
            #expect(count == 0)
        }

        @Test
        func `a module whose package looks up a mangled symbol of it is linked without an import`() throws {
            let count = try `Lint.Rule Tests`.`unimported product Tests`.findings(
                source: "public func now() {}",
                caller: "let symbol = \"$s4Time3nowyyF\""
            )
            #expect(count == 0)
        }
    }

    extension `Lint.Rule Tests`.`unimported product Tests`.Integration {
        @Test
        func `controls hold`() {
            let outcomes = Lint.Rule.`unimported product`.outcomes()
            #expect(outcomes.contains { $0.expected.count > 0 })
            for outcome in outcomes { #expect(outcome.holds, "\(outcome)") }
        }
    }
#endif
