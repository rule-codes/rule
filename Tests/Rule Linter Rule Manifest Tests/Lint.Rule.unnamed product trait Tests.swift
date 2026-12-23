#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Scope
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `unnamed product trait Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`unnamed product trait Tests` {
        struct Fixture {
            let folder: Swift::String
            var root: Swift::String { folder + "/owner" }

            init(
                traits: Swift::String?,
                files: [Swift::String: Swift::String],
                sibling: Swift::Bool = false,
                resolved: [Swift::String: Swift::String]? = nil
            ) throws {
                folder = try Lint.Source.Fixture.temporary(prefix: "unnamed-product-trait-tests-")
                let manifest =
                    "let package = Package(name: \"owner\", dependencies: ["
                    + ".package(url: \"https://github.com/rule-codes/router\", branch: \"main\""
                    + (traits.map { ", traits: \($0)" } ?? "") + ")], targets: ["
                    + ".target(name: \"Owner\", dependencies: ["
                    + ".product(name: \"Router\", package: \"router\"), "
                    + ".product(name: \"Router Reply\", package: \"router\")])])"
                try Lint.Source.Fixture.write(manifest, to: folder + "/owner/Package.swift")
                let resolvedCheckout = folder + "/owner/.build/checkouts/router"
                let upstream =
                    "let package = Package(name: \"router\", products: ["
                    + ".library(name: \"Router\", targets: [\"Router\"]), "
                    + ".library(name: \"Router Reply\", targets: [\"Router Reply\"])], "
                    + "traits: [.trait(name: \"Either\")], targets: ["
                    + ".target(name: \"Router\"), .target(name: \"Router Reply\")])"
                var checkouts = [(sibling ? folder + "/router" : resolvedCheckout, files)]
                if let resolved { checkouts.append((resolvedCheckout, resolved)) }
                for (checkout, files) in checkouts {
                    try Lint.Source.Fixture.write(upstream, to: checkout + "/Package.swift")
                    try Lint.Source.Fixture.write("public enum Router {}", to: checkout + "/Sources/Router/Router.swift")
                    for (name, text) in files {
                        try Lint.Source.Fixture.write(text, to: checkout + "/Sources/Router Reply/" + name)
                    }
                }
            }

            func observation() -> Lint.Rule.Observation {
                defer { Lint.Source.Fixture.remove(folder) }
                let path = root + "/Package.swift"
                let parsed = Lint.Source.parsed(
                    from: Lint.Rule.Scope.File.text(at: path) ?? "",
                    file: Lint.Source.Name(path),
                    path: Path::Path(stringLiteral: "Package.swift")
                )
                return Lint.Rule.`unnamed product trait`.observe(parsed, .warning)
            }
        }

        static let gated = "#if Either\npublic enum Reply {}\n#endif"
    }

    extension `Lint.Rule Tests`.`unnamed product trait Tests`.Unit {
        @Test
        func `a product wholly behind a trait the declaration does not name is flagged once`() throws {
            let observation = try `Lint.Rule Tests`.`unnamed product trait Tests`.Fixture(
                traits: nil,
                files: [
                    "Reply.swift": `Lint.Rule Tests`.`unnamed product trait Tests`.gated,
                    "Status.swift": "import Router\n#if Either\npublic enum Status {}\n#endif",
                ]
            ).observation()
            #expect(observation.coverage == .measured)
            #expect(observation.findings.count == 1)
            #expect(observation.findings.first?.message.hasPrefix("[unnamed product trait] [I7]:") == true)
            #expect(
                observation.findings.first?.message.contains(
                    "`Owner` takes `Router Reply` of `router`, whose target `Router Reply` is behind the trait `Either`"
                ) == true
            )
        }

        @Test
        func `a declaration that names the trait is clean, as a string or as a conditional trait`() throws {
            let string = try `Lint.Rule Tests`.`unnamed product trait Tests`.Fixture(
                traits: "[\"Either\"]",
                files: ["Reply.swift": `Lint.Rule Tests`.`unnamed product trait Tests`.gated]
            ).observation()
            let conditional = try `Lint.Rule Tests`.`unnamed product trait Tests`.Fixture(
                traits: "[.trait(name: \"Either\", condition: .when(traits: [\"Replies\"]))]",
                files: ["Reply.swift": `Lint.Rule Tests`.`unnamed product trait Tests`.gated]
            ).observation()
            #expect(string.findings.isEmpty)
            #expect(conditional.findings.isEmpty)
        }

        @Test
        func `another trait named does not stand for the one that gates the product`() throws {
            let observation = try `Lint.Rule Tests`.`unnamed product trait Tests`.Fixture(
                traits: "[\"Tagged\"]",
                files: ["Reply.swift": `Lint.Rule Tests`.`unnamed product trait Tests`.gated]
            ).observation()
            #expect(observation.findings.count == 1)
        }

        @Test
        func `the dependency is read from a sibling checkout when the package has none`() throws {
            let observation = try `Lint.Rule Tests`.`unnamed product trait Tests`.Fixture(
                traits: nil,
                files: ["Reply.swift": `Lint.Rule Tests`.`unnamed product trait Tests`.gated],
                sibling: true
            ).observation()
            #expect(observation.findings.count == 1)
        }

        @Test
        func `a sibling checkout is read before an older resolved copy`() throws {
            let observation = try `Lint.Rule Tests`.`unnamed product trait Tests`.Fixture(
                traits: nil,
                files: ["Reply.swift": `Lint.Rule Tests`.`unnamed product trait Tests`.gated],
                sibling: true,
                resolved: ["Reply.swift": "public enum Reply {}"]
            ).observation()
            #expect(observation.findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`unnamed product trait Tests`.`Edge Case` {
        @Test
        func `a target with one file outside the gate is not behind the trait`() throws {
            let observation = try `Lint.Rule Tests`.`unnamed product trait Tests`.Fixture(
                traits: nil,
                files: [
                    "Reply.swift": `Lint.Rule Tests`.`unnamed product trait Tests`.gated,
                    "Status.swift": "public enum Status {}",
                ]
            ).observation()
            #expect(observation.findings.isEmpty)
        }

        @Test
        func `a gate on a name that is no trait of the package is not judged`() throws {
            let observation = try `Lint.Rule Tests`.`unnamed product trait Tests`.Fixture(
                traits: nil,
                files: ["Reply.swift": "#if DEBUG\npublic enum Reply {}\n#endif"]
            ).observation()
            #expect(observation.findings.isEmpty)
        }

        @Test
        func `a dependency that is not on disk is not judged`() throws {
            let fixture = try `Lint.Rule Tests`.`unnamed product trait Tests`.Fixture(traits: nil, files: [:])
            Lint.Source.Fixture.remove(fixture.folder + "/owner/.build")
            #expect(fixture.observation().findings.isEmpty)
        }
    }
#endif
