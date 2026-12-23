#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing
    import Text

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `target kind Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`target kind Tests` {
        static func observation(_ source: Swift::String) -> Lint.Rule.Observation {
            Lint.Rule.`target kind`.observe(Lint.Source.parsed(from: source, file: "Package.swift"), .warning)
        }
    }

    extension `Lint.Rule Tests`.`target kind Tests`.Unit {
        @Test
        func `a system library not named Shims is flagged`() {
            let observation = `Lint.Rule Tests`.`target kind Tests`.observation(
                """
                let package = Package(
                    name: "swift-owner",
                    products: [.library(name: "Owner", targets: ["Owner"])],
                    targets: [
                        .target(name: "Owner", dependencies: ["CZlib"]),
                        .systemLibrary(name: "CZlib"),
                    ]
                )
                """
            )
            #expect(observation.findings.count == 1)
            #expect(observation.findings.first?.location.line == 6)
            #expect(observation.findings.first?.message.contains("`CZlib` is a C target") == true)
        }

        @Test
        func `a dynamic product and a vended executable are each flagged`() {
            let observation = `Lint.Rule Tests`.`target kind Tests`.observation(
                """
                let package = Package(
                    name: "swift-owner",
                    products: [
                        .library(name: "Owner", type: .dynamic, targets: ["Owner"]),
                        .executable(name: "owner", targets: ["Owner Tool"]),
                    ],
                    targets: [.target(name: "Owner"), .executableTarget(name: "Owner Tool")]
                )
                """
            )
            #expect(observation.findings.count == 2)
            #expect(observation.findings.map(\.location.line) == [4, 5])
        }

        @Test
        func `a static library product and a fixture executable are clean`() {
            let observation = `Lint.Rule Tests`.`target kind Tests`.observation(
                """
                let package = Package(
                    name: "swift-owner",
                    products: [.library(name: "Owner", type: .static, targets: ["Owner"])],
                    targets: [
                        .target(name: "Owner"),
                        .target(name: "Owner Shims", cSettings: [.define("OWNER")]),
                        .executableTarget(name: "Owner Fixture"),
                    ]
                )
                """
            )
            #expect(observation.findings.isEmpty)
            #expect(observation.applicability == .applicable)
        }
    }

    extension `Lint.Rule Tests`.`target kind Tests`.`Edge Case` {
        @Test
        func `a package with no library product is not judged`() {
            let observation = `Lint.Rule Tests`.`target kind Tests`.observation(
                """
                let package = Package(
                    name: "owner",
                    products: [.executable(name: "owner", targets: ["Owner"])],
                    targets: [.executableTarget(name: "Owner")]
                )
                """
            )
            #expect(observation.applicability == .inapplicable)
        }
    }
#endif
