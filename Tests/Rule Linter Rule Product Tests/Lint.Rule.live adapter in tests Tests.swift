#if Command
    import Lint
    import Lint_Place
    import Lint_Rule
    import Testing

    @testable import Rule_Linter_Rule_Manifest
    @testable import Rule_Linter_Rule_Product

    extension `Lint.Rule Tests` {
        @Suite
        struct `live adapter in tests Tests` {
            static let targets = """
                .target(name: "Census"),
                .target(name: "Census Command Line", dependencies: ["Census", .product(name: "Process", package: "process")]),
                .target(name: "Census Feature", dependencies: ["Census"]),
                .target(name: "Census App", dependencies: ["Census Feature", "Census Command Line"]),
                .target(name: "Census Test Support", dependencies: ["Census"]),
                """

            static func findings(_ tests: Swift::String) -> [Diagnostic.Record] {
                Lint.Rule.`live adapter in tests`.findings(
                    "let package = Package(name: \"census\", targets: [\n\(targets)\n\(tests)\n])",
                    at: "Package.swift"
                )
            }

            @Test
            func `a test that reaches a live adapter through another target is a finding with the path`() {
                let findings = Self.findings(#".testTarget(name: "Census App Tests", dependencies: ["Census App", "Census Test Support"])"#)
                #expect(findings.count == 1)
                #expect(findings.first?.message.contains("`Census App Tests` → `Census App` → `Census Command Line`") == true)
                #expect(findings.first?.message.contains("`Process` of `process`, child processes") == true)
            }

            @Test
            func `the adapter's own contract suite has no finding`() {
                #expect(Self.findings(#".testTarget(name: "Census Command Line Tests", dependencies: ["Census Command Line"])"#).isEmpty)
            }

            @Test
            func `a feature test over test values has no finding`() {
                #expect(Self.findings(#".testTarget(name: "Census Feature Tests", dependencies: ["Census Feature", "Census Test Support"])"#).isEmpty)
            }

            @Test
            func `a target that imports a system framework is a live adapter, and one that only draws is not`() {
                let graph = Manifest.Graph(
                    tree: Lint.Source.parsed(
                        from: """
                            let package = Package(name: "census", targets: [
                                .target(name: "Census Sound"),
                                .target(name: "Census View"),
                                .testTarget(name: "Census View Tests", dependencies: ["Census View"]),
                                .testTarget(name: "Census Player Tests", dependencies: ["Census Sound"]),
                            ])
                            """,
                        file: Lint.Source.Name("Package.swift")
                    ).tree
                )
                let imports: [Swift::String: Swift::Set<Swift::String>] = ["Census Sound": ["AVFoundation"], "Census View": ["SwiftUI", "CoreGraphics"]]
                let live = Product.Live(graph: graph) { imports[$0.name] ?? [] }
                #expect(live.adapters == ["Census Sound": "`AVFoundation`"])
                #expect(productLiveAdapterFindings(live).count == 1)
            }
        }
    }
#endif
