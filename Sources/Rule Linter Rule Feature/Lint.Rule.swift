public import Lint
internal import Rule_Linter_Rule_Seam

extension Lint.Rule {

    public static let `user defaults` = Lint.Rule(
        id: "user defaults",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "user defaults in feature",
                source: """
                    @Feature struct Sweep {
                      func remembered() -> Bool { UserDefaults.standard.bool(forKey: "sweep") }
                    }
                    """,
                path: "Controls/FeatureUserDefaults.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "user defaults in an adapter",
                source: """
                    extension Preferences {
                      static func defaults() -> Bool { UserDefaults.standard.bool(forKey: "shown") }
                    }
                    """,
                path: "Sources/Lookout Platform/Preferences.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "user defaults in a test",
                source: """
                    struct Fixture {
                      func reset() { UserDefaults.standard.removeObject(forKey: "shown") }
                    }
                    """,
                path: "Tests/Lookout Tests/Fixture.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Feature.observe(
            .userDefaults,
            identifier: "user defaults",
            citation: "S1",
            statement: "An app persists nothing in `UserDefaults` or `@AppStorage`: what it keeps lives in SQLite.",
            message: "This rule checks for `UserDefaults` references, `@AppStorage` and `.appStorage` keys "
                + "\(Lint.Feature.reach). Everything an app persists lives in SQLite. Fix: "
                + "store the value in a table and read it through the screen's `Observing<…>.State` field; a "
                + "one-time carry of old defaults is suppressed with its reason.",
            reach: .app
        )
    )

    public static let `feature with animation` = Lint.Rule(
        id: "feature with animation",
        default: .warning,
        controls: [
            .init(
                id: "feature with animation in feature",
                source: """
                    @Feature struct Sweep {
                      func flag() { withAnimation { } }
                    }
                    """,
                path: "Controls/FeatureWithAnimation.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "feature with animation outside feature",
                source: """
                    struct Helper {
                      func flag() { withAnimation { } }
                    }
                    """,
                path: "Controls/FeatureWithAnimationOutside.swift",
                expectation: .clean
            ),
            .init(
                id: "feature with animation in a swift-feature target",
                source: """
                    import Feature
                    struct Helper {
                      func flag() { withAnimation { } }
                    }
                    """,
                path: "Sources/Lookout Feature/Inbox.swift",
                expectation: .findings(1)
            ),
        ],
        observe: Lint.Feature.observe(
            .withAnimation,
            identifier: "feature with animation",
            citation: "A1 A2",
            statement: "A feature names no SwiftUI type: no `withAnimation`.",
            message: "This rule checks for `withAnimation` calls \(Lint.Feature.scope). A feature names no "
                + "SwiftUI type. Fix: a change from the database or a stream animates "
                + "through `Observing(...).animation()`; state an effect sets after an `await` lands through "
                + "`store.modify(.animated) { }`; a gesture animates in the view, `withAnimation { store.send(...) }`."
        )
    )

    public static let `observing animation` = Lint.Rule(
        id: "observing animation",
        default: .warning,
        controls: [
            .init(
                id: "observing without animation",
                source: """
                    @Feature struct Monitor {
                      var body: some Feature { Scope(\\.snapshot) { Observing<Spindles.Primary>(spindles) } }
                    }
                    """,
                path: "Controls/ObservingUnanimated.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "observing animated, after list",
                source: """
                    @Feature struct Monitor {
                      var body: some Feature {
                        Scope(\\.snapshot) { Observing<Spindles.Primary>(spindles).animation() }
                        Scope(\\.rows) { Observing(library).list(\\.list).animation(.default) }
                      }
                    }
                    """,
                path: "Controls/ObservingAnimated.swift",
                expectation: .clean
            ),
            .init(
                id: "observing state is not an observation",
                source: """
                    @Feature struct Monitor {
                      struct State { var snapshot = Observing<Spindles.Primary>.State(.init()) }
                    }
                    """,
                path: "Controls/ObservingState.swift",
                expectation: .clean
            ),
            .init(
                id: "observing without animation in an interface feature",
                source: """
                    @InterfaceFeature extension Rulings.Read: FeatureProtocol {
                      var body: some Feature.Protocol { Observing(self); Presenting(\\.page) }
                    }
                    """,
                path: "Controls/InterfaceObservingUnanimated.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "observing animated in an interface feature",
                source: """
                    @InterfaceFeature extension Rulings.Read: FeatureProtocol {
                      var body: some Feature.Protocol { Observing(self).animation(); Presenting(\\.page) }
                    }
                    @Feature struct Inbox {
                      var body: some Feature.Protocol {
                        Scope(\\.listing) { Observing<Inbox.Primary>(inbox).list(\\.list).animation() }
                      }
                      struct State { var listing = Observing<Inbox.Primary>.State(.init()) }
                    }
                    """,
                path: "Controls/InterfaceObservingAnimated.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Feature.observe(
            .observingUnanimated,
            identifier: "observing animation",
            citation: "A1",
            statement: "A feature's `Observing(…)` ends in `.animation(…)`, so a change from the database animates where it lands.",
            message: "This rule checks for an `Observing(…)` whose chain of calls does not end in `.animation(…)` "
                + "\(Lint.Feature.scope). A change from the database or a stream reaches the main "
                + "actor on a later turn than the write, so it can only animate where it lands. Fix: "
                + "`Observing(…).animation()`, after `.list(_:)` when the request can name the same list."
        )
    )

    public static let `unlanded modify` = Lint.Rule(
        id: "unlanded modify",
        default: .warning,
        controls: [
            .init(
                id: "plain modify after an await",
                source: """
                    @Feature struct Report {
                      var body: some Feature {
                        Update { state, action in
                          store.addTask {
                            let crash = await crashes.latest()
                            try store.modify { $0.crash = crash }
                          }
                        }
                      }
                    }
                    """,
                path: "Controls/UnlandedModify.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "landed modify, and a modify before any await",
                source: """
                    @Feature struct Report {
                      var body: some Feature {
                        Update { state, action in
                          store.addTask {
                            try store.modify { $0.loading = true }
                            let crash = await crashes.latest()
                            try store.modify(.animated) { $0.crash = crash }
                            try store.modify(.immediate) { $0.frame = 0 }
                            try store.modify(animation: .spring) { $0.pill = true }
                          }
                        }
                      }
                    }
                    """,
                path: "Controls/LandedModify.swift",
                expectation: .clean
            ),
            .init(
                id: "plain modify after an await in swift-feature",
                source: """
                    @Feature struct Report {
                      var body: some Feature.Protocol {
                        Update { state, action in
                          store.addTask {
                            let crash = await crashes.latest()
                            store.modify { $0.crash = crash }
                          }
                        }
                      }
                    }
                    """,
                path: "Controls/UnlandedModifyFeature.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "landed modify without try in swift-feature",
                source: """
                    @Feature struct Report {
                      var body: some Feature.Protocol {
                        Update { state, action in
                          store.addTask {
                            store.modify { $0.loading = true }
                            let crash = await crashes.latest()
                            store.modify(.animated) { $0.crash = crash }
                            store.modify(.immediate) { $0.frame = 0 }
                            store.modify(animation: .spring) { $0.pill = true }
                          }
                        }
                      }
                    }
                    """,
                path: "Controls/LandedModifyFeature.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Feature.observe(
            .unlandedModify,
            identifier: "unlanded modify",
            citation: "A2",
            statement: "A `store.modify { }` after an `await` says how it lands: `.animated` or `.immediate`.",
            message: "This rule checks for `store.modify { }` after an `await` in a `store.addTask` closure "
                + "\(Lint.Feature.scope). Such a change lands outside the transaction of the send "
                + "that started it. Fix: say how it lands, `try store.modify(.animated) { }`, or `.immediate` for a "
                + "frame of a picture or a value read before anything is shown."
        )
    )

    public static let `derived state` = Lint.Rule(
        id: "derived state",
        default: .warning,
        controls: [
            .init(
                id: "a computed collection on State",
                source: """
                    @Feature struct Monitor {
                      struct State {
                        var snapshot: [Entry] = []
                        var entries: [Entry] { snapshot.filter { !$0.hidden } }
                      }
                    }
                    extension Monitor.State {
                      var stuck: [Entry] { entries.sorted { $0.age < $1.age } }
                      var waiting: Entry? { entries.first { $0.waiting } }
                    }
                    """,
                path: "Controls/DerivedState.swift",
                expectation: .findings(3)
            ),
            .init(
                id: "a stored collection, and computed reads that build nothing",
                source: """
                    @Feature struct Monitor {
                      struct State {
                        var entries: [Entry] = []
                        var sampled: Bool { snapshot != nil }
                        var shown: Shown { preferences.value ?? Shown() }
                        var count: Int { entries.count }
                        var mail: URL? { report.crash.flatMap { feedback($0) }.map { $0 } }
                      }
                      func project(_ state: inout State) { state.entries = state.snapshot.filter { $0.shown } }
                    }
                    """,
                path: "Controls/StoredState.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Feature.observe(
            .derivedState,
            identifier: "derived state",
            statement: "A feature's `State` stores what it derives from a collection; no computed property filters, maps, sorts, groups or searches one.",
            message: "This rule checks for a computed property on a feature's `State` that filters, maps, sorts, "
                + "groups or searches a collection \(Lint.Feature.scope). It runs on every read, "
                + "and a view reading it re-runs it on every body evaluation. Fix: store the "
                + "derived value and compute it once per input change, in `onChange` of its stored inputs; or let "
                + "SQL derive it (S1)."
        )
    )

    public static let `change of computed` = Lint.Rule(
        id: "change of computed",
        default: .warning,
        controls: [
            .init(
                id: "onChange of a computed property",
                source: """
                    @Feature struct Monitor {
                      struct State { var a = 0; var b = 0; var total: Int { a + b } }
                      var body: some Feature {
                        EmptyFeature().onChange(of: store.total) { _, _, state in }
                      }
                    }
                    """,
                path: "Controls/ChangeOfComputed.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "onChange of stored state",
                source: """
                    @Feature struct Monitor {
                      struct State { var a = 0; var b = 0; var total: Int { a + b } }
                      var body: some Feature {
                        EmptyFeature()
                          .onChange(of: store.a) { _, _, state in }
                          .onChange(of: store.settings.preferences.value?.agents) { _, _, state in }
                          .onChange(of: store.projection.total) { _, _, state in }
                      }
                    }
                    """,
                path: "Controls/ChangeOfStored.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Feature.observe(
            .changeOfComputed,
            identifier: "change of computed",
            statement: "A view observes stored state with `onChange(of:)`, never a computed property of the feature's `State`.",
            message: "This rule checks for `onChange(of: store.x)` where `x` is "
                + "computed on a feature's `State` \(Lint.Feature.scope). The store evaluates the value "
                + "on every body evaluation, not once per action. Fix: observe the stored properties it is made of."
        )
    )

    public static let `device check` = Lint.Rule(
        id: "device check",
        default: .warning,
        controls: [
            .init(
                id: "device checks",
                source: """
                    struct Layout {
                      var compact: Bool { UIDevice.current.userInterfaceIdiom == .phone || UIScreen.main.bounds.width < 400 }
                    }
                    """,
                path: "Sources/Almanac SwiftUI/Layout.swift",
                expectation: .findings(3)
            ),
            .init(
                id: "size classes",
                source: """
                    struct Layout: View {
                      @Environment(\\.horizontalSizeClass) var size
                      var body: some View { Text("A") }
                    }
                    """,
                path: "Sources/Almanac SwiftUI/Layout.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Feature.observe(
            .deviceCheck,
            identifier: "device check",
            citation: "T6",
            statement: "An app reads no device: no `UIDevice`, `userInterfaceIdiom` or `UIScreen.main`.",
            message: "This rule checks for device checks, `UIDevice`, `userInterfaceIdiom` and `UIScreen.main`, "
                + "\(Lint.Feature.reach). iOS and macOS stay at parity from one declaration. Fix: "
                + "let the system adapt (size classes, `NavigationSplitView`); a platform branch only for an API that "
                + "differs, with a comment saying which.",
            reach: .app
        )
    )
}

extension Lint.Rule {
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
                id: "state library in an app leaf",
                source: #"""
                    let package = Package(name: "acme-books-app", dependencies: [.package(name: "acme-books", path: "..")], targets: [
                        .target(name: "Acme Books Feature")
                    ])
                    """#,
                path: "Package.swift",
                expectation: .findings(1),
                files: ["Sources/Acme Books Feature/Shelf.swift": "import ComposableArchitecture\nimport Feature"]
            ),
            .init(
                id: "state library in a leaf nested in the repository",
                source: #"let package = Package(name: "acme-books-app", targets: [.target(name: "Acme Books SwiftUI")])"#,
                path: "acme-books-app/Package.swift",
                expectation: .findings(1),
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
                    guard Lint.Seam.Role.isStateLibrary(site.module),
                        site.module != "ComposableArchitecture1"
                    else { return nil }
                    return "[state library] [L3]: Logic lives in rule.codes' `feature`, and no code of a product, "
                        + "root or leaf, names another state library. Here: `\(site.module)` is imported. Fix: write "
                        + "the feature with `feature`'s `@Feature`."
                }
            }
            return Lint.Feature.observe(
                .composableArchitecture1,
                identifier: "state library",
                statement: "Logic lives in rule.codes' `feature`: no code uses the first Composable Architecture.",
                message: "[L3] This rule checks for the first Composable Architecture: `import ComposableArchitecture1`, "
                    + "`@Reducer`, `Reduce`, `@ObservableState`, `ViewStore` \(Lint.Feature.reach). Logic lives in "
                    + "rule.codes' `feature`. Fix: `@Feature` and `Update` from `feature`.",
                reach: .app
            )(source, severity)
        }
    )
}
