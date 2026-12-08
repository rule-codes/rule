public import Lint
internal import Rule_Linter_Rule_Seam

extension Lint.Rule {
    /// L3: logic lives in rule.codes' `feature`, and no code names another state library. In a product's root, no
    /// target imports the Composable Architecture or its bridge; in every source file of a product, leaves included,
    /// no code uses the first Composable Architecture (`@Reducer`, `Reduce`, `@ObservableState`, `ViewStore`).
    public static let `state library` = Lint.Rule(
        id: "state library",
        default: .warning,
        controls: [
            .init(
                id: "state library imported in a root",
                source: #"let package = Package(name: "acme-books", targets: [.target(name: "Acme Books Feature")])"#,
                path: "Package.swift",
                expectation: .findings(2),
                files: [
                    "Sources/Acme Books Feature/Shelf.swift":
                        "import ComposableArchitecture\nimport Interface_ComposableArchitecture"
                ]
            ),
            .init(
                id: "state library in an app leaf, and feature in a root",
                source: #"""
                    let package = Package(name: "acme-books-app", dependencies: [.package(name: "acme-books", path: "..")], targets: [
                        .target(name: "Acme Books Feature")
                    ])
                    """#,
                path: "Package.swift",
                expectation: .clean,
                files: ["Sources/Acme Books Feature/Shelf.swift": "import ComposableArchitecture\nimport Feature"]
            ),
            .init(
                id: "state library in a leaf nested in the repository",
                source: #"let package = Package(name: "acme-books-app", targets: [.target(name: "Acme Books SwiftUI")])"#,
                path: "acme-books-app/Package.swift",
                expectation: .clean,
                files: ["acme-books-app/Sources/Acme Books SwiftUI/Shelf.swift": "import ComposableArchitecture"]
            ),
            .init(
                id: "state library feature imported in a root",
                source: #"let package = Package(name: "acme-books", targets: [.target(name: "Acme Books Feature")])"#,
                path: "Package.swift",
                expectation: .clean,
                files: ["Sources/Acme Books Feature/Shelf.swift": "import Feature\nimport Feature_Interface"]
            ),
            .init(
                id: "state library the first Composable Architecture",
                source: """
                    import ComposableArchitecture1
                    @Reducer struct Sweep {
                      @ObservableState struct State {}
                      var body: some Reducer<State, Action> { Reduce { state, action in .none } }
                    }
                    struct Row { let store: ViewStoreOf<Sweep> }
                    """,
                path: "Sources/Acme Books Feature/Sweep.swift",
                expectation: .findings(5)
            ),
            .init(
                id: "state library a feature",
                source: """
                    import Feature
                    @Feature struct Sweep {
                      struct State {}
                      var body: some Feature { Update { state, action in } }
                    }
                    """,
                path: "Sources/Acme Books Feature/Sweep.swift",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            guard Lint.Seam.Manifest.prefix(of: source.path.underlying) == nil else {
                return Lint.Seam.observation(of: source, severity: severity, identifier: "state library") { site in
                    guard !Lint.Seam.Role.isLeaf(site.manifest), Lint.Seam.Role.isStateLibrary(site.module),
                        site.module != "ComposableArchitecture1"
                    else { return nil }
                    return "[state library] [L3]: `\(site.module)` is imported in a product's root. Logic lives in "
                        + "rule.codes' `feature`, and no code names another state library; the Composable "
                        + "Architecture stays only in an app leaf that has not left it. Fix: write the feature with "
                        + "`feature`'s `@Feature`."
                }
            }
            return Lint.Feature.observe(
                .composableArchitecture1,
                identifier: "state library",
                message: "[L3] This rule checks for the first Composable Architecture: `import ComposableArchitecture1`, "
                    + "`@Reducer`, `Reduce`, `@ObservableState`, `ViewStore` \(Lint.Feature.reach). Logic lives in "
                    + "rule.codes' `feature`. Fix: `@Feature` and `Update` from `feature`.",
                reach: .app
            )(source, severity)
        }
    )
}
