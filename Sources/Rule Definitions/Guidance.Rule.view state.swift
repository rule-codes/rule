#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `view state`: Self {
            Self(
                "view state",
                statement: "A view holds no state: no `@State` or other stored wrapper, no `@Observable` class and no stored closure.",
                reason: nil,
                basis: .judgement("S2"),
                fix: "move the state into the feature's `State` and read it through `store`; replace a stored closure with "
                    + "`store.send(.case)`; anything persisted lives in SQLite.",
                cases: [
                    .init(
                        "held",
                        citing: ["S2", "S3"],
                        "A view holds no state: no `@State` or other stored wrapper, no `@Observable` class and no stored closure. "
                            + "Here: ‹detail›. This rule checks view properties declared with `@State`, `@StateObject`, `@ObservedObject`, "
                            + "`@AppStorage` or `@SceneStorage`, properties whose type is an `@Observable` class declared in this package, "
                            + "and stored properties of function type, in types conforming to `View`, `ViewModifier` or a SwiftUI style "
                            + "protocol and in extensions of them (types conforming to `UIViewRepresentable` or `NSViewRepresentable`, and "
                            + "their `Coordinator`, are exempt). A view holds no state; the one exception is the hover flag of "
                            + "`‹modifiers›`. Fix: move the state into the feature's `State` and read it through `store`; replace a stored "
                            + "closure with `store.send(.case)`; anything persisted lives in SQLite."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "state wrappers, `@Observable` class properties and stored closures of views, passing over the hover flag of a "
                        + "hover modifier",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "wrapper and closure",
                        at: "Controls/ViewState.swift",
                        count: 2,
                        """
                        struct Row: View {
                          @State var expanded = false
                          let onTap: () -> Void
                          var body: some View { Text("A") }
                        }
                        """
                    ),
                    .breach(
                        "reads the database",
                        at: "Controls/ViewStateDatabase.swift",
                        count: 2,
                        """
                        struct Inbox: View {
                          @FetchAll var letters: [Letter]
                          @Dependency(\\.defaultDatabase) var database
                          var body: some View { List(letters) { Text($0.title) } }
                        }
                        """
                    ),
                    .passes(
                        "allowed properties",
                        at: "Controls/ViewStateAllowed.swift",
                        """
                        struct Row: View {
                          @Bindable var store: StoreOf<Feature>
                          @Namespace var namespace
                          @FocusState var focused: Bool
                          var body: some View { Text("A") }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
