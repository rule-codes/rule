#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Feature

    @Suite
    struct `Lint.Rule.Method.Sugar Tests` {
        @Test
        func `controls hold`() {
            for outcome in Lint.Rule.`method sugar`.outcomes() {
                #expect(outcome.holds, "\(outcome)")
            }
        }

        @Test
        func `in a core target logic is static and a method only forwards, while a feature writes methods freely`() {
            let source = """
                extension Snapshot {
                  static func health(of entry: Entry, in snapshot: Self) -> Health { snapshot.healths[entry.pid] ?? .idle }
                  func health(_ entry: Entry) -> Health { Self.health(of: entry, in: self) }
                  func origin(_ entry: Entry) -> Origin { origins[entry.pid] ?? Origin(entry) }
                }
                """
            let core = Lint.Rule.`method sugar`.observe(
                Lint.Source.parsed(from: source, file: "Sources/Spindles/Snapshot.swift", path: Path::Path(stringLiteral: "Sources/Spindles/Snapshot.swift")),
                .warning
            )
            .findings
            let feature = Lint.Rule.`method sugar`.observe(
                Lint.Source.parsed(from: source, file: "Sources/App Feature/Snapshot.swift", path: Path::Path(stringLiteral: "Sources/App Feature/Snapshot.swift")),
                .warning
            ).findings
            #expect(core.map { "\($0.location.line)" } == ["4"])
            #expect(feature.isEmpty)
        }

        @Test
        func `a composition in an app or server leaf writes methods freely, as a feature does`() {
            let source = """
                extension Dependency.Values {
                  mutating func bootstrap() { stats = .live }
                }
                """
            for path in ["orchard-app/Sources/Orchard App/Bootstrap.swift", "acme-books-server/Sources/Acme Books Server/Bootstrap.swift"] {
                let findings = Lint.Rule.`method sugar`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(path), path: Path::Path(stringLiteral: path)), .warning).findings
                #expect(findings.isEmpty, "\(path)")
            }
            let core = Lint.Rule.`method sugar`.observe(
                Lint.Source.parsed(from: source, file: "Sources/Orchard/Bootstrap.swift", path: Path::Path(stringLiteral: "Sources/Orchard/Bootstrap.swift")),
                .warning
            )
            .findings
            #expect(core.count == 1)
        }
    }
#endif
