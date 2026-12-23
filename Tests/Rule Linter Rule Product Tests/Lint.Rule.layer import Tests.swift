#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `layer import Tests` {
            @Test
            func `a root test target on a WebKit or CloudKit adapter is flagged`() {
                let findings = Lint.Rule.`layer import`.findings(
                    """
                    let package = Package(
                        name: "census",
                        targets: [
                            .target(name: "Census"),
                            .testTarget(name: "Census Tests", dependencies: [
                                "Census",
                                "Census WebKit",
                                .product(name: "SQLite CloudKit", package: "sqlite"),
                            ]),
                        ]
                    )
                    """,
                    at: "Package.swift"
                )
                #expect(findings.count == 2)
            }

            @Test
            func `names from constants and dependency accessors are read, and the edges behind them judged`() {
                let read = Lint.Rule.`layer import`.observation(
                    """
                    let package = Package(
                        name: "census",
                        targets: [
                            .target(name: .core, dependencies: [.words]),
                            .target(name: .core + " Feature", dependencies: [.store, .words]),
                            .target(name: "Census Words"),
                            .target(name: "Census Store"),
                        ]
                    )
                    extension String { static let core: Self = "Census" }
                    extension Target.Dependency {
                        static let store: Self = .target(name: .core + " Store")
                        static var words: Self { .target(name: "Census Words") }
                    }
                    let shared: [Target.Dependency] = [.target(name: computed)]
                    """,
                    at: "Package.swift"
                )
                #expect(read.coverage == .measured)
                #expect(read.findings.count == 1)
                #expect(read.findings.first?.message.contains("`Census Feature` depends on `Census Store`") == true)
            }

            @Test
            func `a target whose name cannot be read leaves the manifest unmeasured, with the reason`() {
                let read = Lint.Rule.`layer import`.observation(
                    "let package = Package(name: \"census\", targets: [.target(name: computed)])",
                    at: "Package.swift"
                )
                let reason = "a target whose name is neither a string literal nor a constant of an extension of String"
                #expect(read.coverage == .unmeasured(.unsupportedSourceShape(reason)))
            }
        }
    }
#endif
