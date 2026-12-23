#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite struct `default isolation Tests` {
            static func findings(_ manifest: Swift::String) -> Swift::Int {
                Lint.Rule.`default isolation`.observe(Lint.Source.parsed(from: manifest, file: "Package.swift"), .warning).findings.count
            }

            static func package(_ targets: Swift::String) -> Swift::String {
                "let package = Package(name: \"Fixture\", targets: [\(targets)])"
            }

            @Test func `a library target with main actor isolation is a finding`() {
                #expect(Self.findings(Self.package(".target(name: \"X\", swiftSettings: [.defaultIsolation(MainActor.self)])")) == 1)
                #expect(
                    Self.findings(
                        "let settings: [SwiftSetting] = [.defaultIsolation(MainActor.self)]\n"
                            + Self.package(".target(name: \"X\", swiftSettings: settings)")
                    ) == 1
                )
                #expect(
                    Self.findings(
                        Self.package(".target(name: \"X\")")
                            + "\nfor target in package.targets { target.swiftSettings = [.defaultIsolation(MainActor.self)] }"
                    ) == 1
                )
            }

            @Test func `a test or executable target, nil isolation and an unused variable are not`() {
                #expect(Self.findings(Self.package(".testTarget(name: \"X Tests\", swiftSettings: [.defaultIsolation(MainActor.self)])")) == 0)
                #expect(Self.findings(Self.package(".executableTarget(name: \"App\", swiftSettings: [.defaultIsolation(MainActor.self)])")) == 0)
                #expect(Self.findings(Self.package(".target(name: \"X\", swiftSettings: [.defaultIsolation(nil)])")) == 0)
                #expect(
                    Self.findings(
                        "let settings: [SwiftSetting] = [.defaultIsolation(MainActor.self)]\n"
                            + Self.package(".target(name: \"X\"), .testTarget(name: \"X Tests\", swiftSettings: settings)")
                    ) == 0
                )
                #expect(
                    Self.findings(
                        Self.package(".target(name: \"X\")")
                            + "\nfor target in package.targets where target.type == .test { target.swiftSettings = [.defaultIsolation(MainActor.self)] }"
                    ) == 0
                )
            }

            @Test func `the rule's controls hold`() {
                for outcome in Lint.Rule.`default isolation`.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }
        }
    }
#endif
