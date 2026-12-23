#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `with animation`: Self {
            Self(
                "with animation",
                statement: "A view animates only store sends: `withAnimation` wraps `store.send(…)` and nothing else.",
                reason: nil,
                basis: .judgement(nil),
                fix: "animate only store sends; state lives in the store, and a change from the database animates through the feature's "
                    + "`Observing(...).animation()`.",
                cases: [
                    .init(
                        "other than a send",
                        "A view animates only store sends: `withAnimation` wraps `store.send(…)` and nothing else. Here: ‹detail›. "
                            + "This rule checks for `withAnimation` calls in types conforming to `View`, `ViewModifier` or a SwiftUI style "
                            + "protocol and in extensions of them (types conforming to `UIViewRepresentable` or `NSViewRepresentable`, and "
                            + "their `Coordinator`, are exempt) whose body is anything other than `store.send(...)` calls. `withAnimation { "
                            + "store.send(.case) }` is how every gesture animates, whether or not the action writes the database. Fix: "
                            + "animate only store sends; state lives in the store, and a change from the database animates through the "
                            + "feature's `Observing(...).animation()`."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "`withAnimation` calls in views whose body is anything other than `store.send(…)`",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "in view",
                        at: "Controls/WithAnimation.swift",
                        """
                        struct Row: View {
                          let store: StoreOf<Feature>
                          var body: some View {
                            Button("Flag") { withAnimation { flagged.toggle() } }
                          }
                        }
                        """
                    ),
                    .passes(
                        "around a store send",
                        at: "Controls/WithAnimationSend.swift",
                        """
                        struct Row: View {
                          let store: StoreOf<Feature>
                          var body: some View {
                            Button("Select All") { withAnimation { store.send(.selectAllButtonTapped) } }
                          }
                        }
                        """
                    ),
                    .passes(
                        "outside view",
                        at: "Controls/WithAnimationModel.swift",
                        """
                        struct Model {
                          func run() { withAnimation { } }
                        }
                        """
                    ),
                    .passes(
                        "around a store send in a swift-feature view",
                        at: "Controls/WithAnimationFeatureSend.swift",
                        """
                        @View(Retrievals.self) struct View {
                          var body: some View {
                            Button("Select All") { withAnimation { store.send(.selectAllButtonTapped) } }
                          }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
