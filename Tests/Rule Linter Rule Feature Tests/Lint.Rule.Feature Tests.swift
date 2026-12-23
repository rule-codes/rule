#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Feature

    @Suite
    struct `Feature Tests` {
        @Suite struct Unit {}
        @Suite struct Integration {}
    }

    extension `Feature Tests` {
        static func findings(
            _ rule: Lint.Rule,
            _ source: Swift::String,
            file: Swift::String = "Sources/Almanac/Sweep.swift"
        ) -> [Diagnostic.Record] {
            rule.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
        }

        static let outside = """
            struct Helper {
              @AppStorage("k") var stored = 0
              func f() { withAnimation { }; _ = UserDefaults.standard }
            }
            """
    }

    extension `Feature Tests`.Unit {
        @Test
        func `user defaults forms fire inside a feature`() {
            let source = """
                @MainActor @Feature public struct Sweep {
                  struct State { @AppStorage("k") var stored = 0 }
                  func f(_ d: UserDefaults) { _ = UserDefaults.standard; @Shared(.appStorage("x")) var x = 0 }
                }
                """
            #expect(`Feature Tests`.findings(.`user defaults`, source).count == 4)
        }

        @Test
        func `outside a feature fires too: what an app persists lives in SQLite wherever it is written`() {
            #expect(`Feature Tests`.findings(.`user defaults`, `Feature Tests`.outside).count == 2)
            #expect(`Feature Tests`.findings(.`user defaults`, `Feature Tests`.outside, file: "Sources/Lookout Platform/Preferences.swift").count == 2)
        }

        @Test
        func `a test does not fire`() {
            #expect(`Feature Tests`.findings(.`user defaults`, `Feature Tests`.outside, file: "Tests/Lookout Tests/Fixture.swift").isEmpty)
            #expect(`Feature Tests`.findings(.`user defaults`, `Feature Tests`.outside, file: "/Users/x/lookout/Tests/Lookout Tests/Fixture.swift").isEmpty)
        }

        @Test
        func `extension of a feature in the same file fires`() {
            let source = """
                extension Almanac { @Feature struct Sweep {} }
                extension Almanac.Sweep { func f() { _ = UserDefaults.standard } }
                """
            #expect(`Feature Tests`.findings(.`user defaults`, source).count == 1)
        }

        @Test
        func `extension of a feature in another file fires`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Sources/Almanac/Sweep.swift": "extension Almanac { @Feature struct Sweep {} }",
                "Sources/Almanac/Sweep+Body.swift": "extension Almanac.Sweep { func f() { withAnimation { } } }",
            ])
            let findings = Lint.Rule.`feature with animation`.observe(
                fixture.parsed("Sources/Almanac/Sweep+Body.swift"),
                .warning
            ).findings
            #expect(findings.count == 1)
        }
    }

    extension `Feature Tests`.Unit {
        @Test
        func `withAnimation fires inside a feature`() {
            let source = "@Feature struct Sweep { func f() { withAnimation(.default) { }; SwiftUI.withAnimation { } } }"
            #expect(`Feature Tests`.findings(.`feature with animation`, source).count == 2)
        }

        @Test
        func `Observing animation does not fire`() {
            let source = "@Feature struct Sweep { var rows = Observing(query).animation() }"
            #expect(`Feature Tests`.findings(.`feature with animation`, source).isEmpty)
        }

        @Test
        func `feature-named attribute lookalikes do not fire`() {
            let source = "@FeatureState struct Sweep { func f() { withAnimation { } } }"
            #expect(`Feature Tests`.findings(.`feature with animation`, source).isEmpty)
        }
    }

    extension `Feature Tests`.Unit {
        @Test(arguments: [
            "Sources/Almanac Feature/Helper.swift",
            "Sources/Almanac Feature/Nested/Helper.swift",
            "Tests/Almanac Feature/Helper.swift",
        ])
        func `every file of a Feature target is in scope`(file: Swift::String) {
            let rule = Lint.Rule.`feature with animation`
            #expect(`Feature Tests`.findings(rule, `Feature Tests`.outside, file: file).count == 1)
            let defaults = Lint.Rule.`user defaults`
            #expect(`Feature Tests`.findings(defaults, `Feature Tests`.outside, file: file).count == (file.hasPrefix("Tests/") ? 0 : 2))
        }

        @Test(arguments: [
            "Helper.swift",
            "Almanac Feature.swift",
            "Sources/Almanac Feature.swift",
            "Sources/Feature/Helper.swift",
            "Sources/AlmanacFeature/Helper.swift",
            "Sources/Almanac Feature Tests/Helper.swift",
            "Sources/Almanac/Almanac Feature/Helper.swift",
            "Sources/ Feature/Helper.swift",
        ])
        func `near misses outside a Feature target do not fire`(file: Swift::String) {
            let rule = Lint.Rule.`feature with animation`
            #expect(`Feature Tests`.findings(rule, `Feature Tests`.outside, file: file).isEmpty)
        }

        @Test
        func `bare filename feature type still fires`() {
            let source = "@Feature struct Sweep { func f() { withAnimation { } } }"
            #expect(`Feature Tests`.findings(.`feature with animation`, source, file: "Sweep.swift").count == 1)
        }
    }

    extension `Feature Tests`.Integration {
        @Test
        func `controls hold for every rule`() {
            let rules: [Lint.Rule] = [
                .`user defaults`, .`feature with animation`, .`observing animation`, .`unlanded modify`, .`derived state`,
                .`change of computed`, .`state library`, .`device check`,
            ]
            for rule in rules {
                let outcomes = rule.outcomes()
                #expect(outcomes.contains { $0.expected.count > 0 }, "\(rule.id)")
                for outcome in outcomes { #expect(outcome.holds, "\(outcome)") }
            }
        }
    }

    extension `Feature Tests`.Unit {
        @Test
        func `a view nested in a feature's namespace is not feature code`() {
            let source = """
                extension Almanac { @Feature struct Sweep {} }
                extension Almanac.Sweep.Row { func f() { withAnimation { } } }
                """
            #expect(`Feature Tests`.findings(.`feature with animation`, source, file: "Sources/Almanac SwiftUI/Row.swift").isEmpty)
        }
    }
#endif
