#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `unanimated send`: Self {
            Self(
                "unanimated send",
                statement: "A view sends to the store inside `withAnimation`.",
                reason: nil,
                basis: .judgement(nil),
                fix: "`_ = withAnimation { store.send(...) }`.",
                cases: [
                    .init(
                        "send",
                        "A view sends to the store inside `withAnimation`. Here: ‹detail›. This rule checks for `store.send(...)` "
                            + "outside `withAnimation` in types conforming to `View`, `ViewModifier` or a SwiftUI style protocol and in "
                            + "extensions of them (types conforming to `UIViewRepresentable` or `NSViewRepresentable`, and their "
                            + "`Coordinator`, are exempt). Every gesture animates where it happens, in one form, whether or not the action "
                            + "writes the database; the store runs a send's synchronous work inside the caller's transaction. Fix: `_ = "
                            + "withAnimation { store.send(...) }`."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "`store.send(…)` in views outside `withAnimation`",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "in a button and a binding",
                        at: "Controls/UnanimatedSend.swift",
                        count: 2,
                        """
                        struct Row: View {
                          let store: StoreOf<Feature>
                          var body: some View {
                            Button("Pause") { store.send(.pauseButtonTapped) }
                            Toggle("On", isOn: Binding(get: { store.on }, set: { store.send(.toggled($0)) }))
                          }
                        }
                        """
                    ),
                    .passes(
                        "animated send",
                        at: "Controls/AnimatedSend.swift",
                        """
                        struct Row: View {
                          let store: StoreOf<Feature>
                          var body: some View {
                            Button("Pause") { _ = withAnimation { store.send(.pauseButtonTapped) } }
                            Toggle("On", isOn: Binding(get: { store.on }, set: { on in _ = withAnimation { store.send(.toggled(on)) } }))
                          }
                        }
                        """
                    ),
                    .passes(
                        "send outside a view",
                        at: "Controls/SendOutsideView.swift",
                        """
                        final class Delegate {
                          func launched() { store.send(.started) }
                        }
                        """
                    ),
                    .breach(
                        "in a swift-feature view",
                        at: "Controls/UnanimatedSendFeature.swift",
                        """
                        @View(Retrievals.self) struct View {
                          var body: some View {
                            Button("Pause") { store.send(.pauseButtonTapped) }
                            Tasks.Failure(store.writes)
                          }
                        }
                        """
                    ),
                    .passes(
                        "animated send in a swift-feature view",
                        at: "Controls/AnimatedSendFeature.swift",
                        """
                        @View(Retrievals.self) struct View {
                          var body: some View {
                            Button("Pause") { _ = withAnimation { store.send(.pauseButtonTapped) } }
                            Tasks.Failure(store.writes)
                          }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
