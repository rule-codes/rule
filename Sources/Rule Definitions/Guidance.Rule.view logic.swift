#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `view logic`: Self {
            Self(
                "view logic",
                statement: "A view computes nothing: no collection work, no task, no lifecycle modifier, no clock, no identifier and no "
                    + "service.",
                reason: nil,
                basis: .judgement("S3"),
                fix: "compute it in SQL (a `@Selection` with exactly the columns the row shows) or in the feature, and have the view "
                    + "read `store` members and send actions.",
                cases: [
                    .init(
                        "computed",
                        citing: ["S3", "T7", "D3"],
                        "A view computes nothing: no collection work, no task, no lifecycle modifier, no clock, no identifier and no "
                            + "service. Here: ‹detail›. This rule checks calls to filter, sorted, sort, reduce, map, compactMap, flatMap, "
                            + "first(where:), last(where:), contains(where:), min, max and allSatisfy (including `.map` passed to "
                            + "`ForEach`); Set and Dictionary construction; `Task`; the `.task`, `.onAppear`, `.onDisappear`, `.onChange` "
                            + "and `.onReceive` modifiers; `Date()`, `Date.now`, `UUID()`, `UserDefaults` and `FileManager`; `Store(` "
                            + "initialisation; and `store.modify` — in types conforming to `View`, `ViewModifier` or a SwiftUI style "
                            + "protocol and in extensions of them (types conforming to `UIViewRepresentable` or `NSViewRepresentable`, and "
                            + "their `Coordinator`, are exempt). Fix: compute it in SQL (a `@Selection` with exactly the columns the row "
                            + "shows) or in the feature, and have the view read `store` members and send actions."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "collection calls, tasks, lifecycle modifiers, clocks, identifiers, services and `store.modify` in views",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "algorithm and lifecycle",
                        at: "Controls/ViewLogic.swift",
                        count: 2,
                        """
                        struct List: View {
                          let store: StoreOf<Feature>
                          var body: some View {
                            ForEach(store.rows.filter(\\.visible)) { Text($0.title) }
                              .onAppear { store.send(.appeared) }
                          }
                        }
                        """
                    ),
                    .breach(
                        "opens and places search",
                        at: "Controls/ViewLogicOpen.swift",
                        count: 3,
                        """
                        struct Inbox: View {
                          var body: some View {
                            Button("Open") { UIApplication.shared.open(url); NSWorkspace.shared.open(url) }
                              .searchable(text: $query, placement: .navigationBarDrawer)
                          }
                        }
                        """
                    ),
                    .passes(
                        "store reads",
                        at: "Controls/ViewLogicStore.swift",
                        """
                        struct List: View {
                          let store: StoreOf<Feature>
                          var body: some View {
                            ForEach(store.rows) { row in Text(row.title) }
                            Button("Done") { store.send(.doneTapped) }
                          }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
