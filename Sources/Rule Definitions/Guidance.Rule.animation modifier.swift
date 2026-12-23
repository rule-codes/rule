#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `animation modifier`: Self {
            Self(
                "animation modifier",
                statement: "A view animates where a change happens: no `.animation(_:)`, `.animation(_:value:)` or `.animation(_:body:)`, and "
                    + "no `Binding.animation(_:)` on a binding that is no store binding.",
                reason: nil,
                basis: .judgement("A4"),
                fix: "animate where the change happens: `withAnimation { store.send(...) }` for a gesture, `$store.x.animation()` for a "
                    + "binding; declare how views come and go with `.transition`, `.contentTransition` and `.symbolEffect`.",
                cases: [
                    .init(
                        "modifier",
                        "A view animates where a change happens: no `.animation(_:)`, `.animation(_:value:)` or `.animation(_:body:)`, "
                            + "and no `Binding.animation(_:)` on a binding that is no store binding. Here: ‹detail›. This rule checks for "
                            + "`.animation(_:)`, `.animation(_:value:)`, `.animation(_:body:)` and `Binding.animation(_:)` on a binding that "
                            + "is no store binding (one rooted at `$store`, or at the projected value of a `Store` or a `@Bindable` "
                            + "property) in types conforming to `View`, `ViewModifier` or a SwiftUI style protocol and in extensions of them "
                            + "(types conforming to `UIViewRepresentable` or `NSViewRepresentable`, and their `Coordinator`, are exempt). An "
                            + "animation scoped to a subtree cannot animate a change outside it, such as a panel's size, and animates its "
                            + "value whichever path changed it. Fix: animate where the change happens: `withAnimation { store.send(...) }` "
                            + "for a gesture, `$store.x.animation()` for a binding; declare how views come and go with `.transition`, "
                            + "`.contentTransition` and `.symbolEffect`."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "the forms of `.animation` in views, passing over a store binding's `.animation(_:)`",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "unscoped and non-store binding",
                        at: "Controls/AnimationModifier.swift",
                        count: 2,
                        """
                        struct Row: View {
                          @Bindable var store: StoreOf<Feature>
                          var body: some View {
                            Toggle("Flag", isOn: $model.flagged.animation())
                              .animation(.default)
                          }
                        }
                        """
                    ),
                    .passes(
                        "value and store binding",
                        at: "Controls/AnimationModifierStoreBinding.swift",
                        """
                        struct Row: View {
                          @Bindable var store: StoreOf<Feature>
                          var body: some View {
                            Toggle("Flag", isOn: $store.flagged.animation())
                          }
                        }
                        """
                    ),
                    .breach(
                        "scoped to a value or a body",
                        at: "Controls/AnimationModifierScoped.swift",
                        count: 2,
                        """
                        struct Row: View {
                          let store: StoreOf<Feature>
                          var body: some View {
                            Text("A")
                              .animation(.default, value: store.flagged)
                              .animation(.default) { $0.opacity(1) }
                          }
                        }
                        """
                    ),
                    .passes(
                        "transition",
                        at: "Controls/AnimationModifierTransition.swift",
                        """
                        struct Row: View {
                          var body: some View { Text("A").transition(.opacity) }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
