#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `unanimated binding`: Self {
            Self(
                "unanimated binding",
                statement: "A store binding is handed on with `.animation()`.",
                reason: nil,
                basis: .judgement(nil),
                fix: "`$store.x.animation()`.",
                cases: [
                    .init(
                        "binding",
                        "A store binding is handed on with `.animation()`. Here: ‹detail›. This rule checks for a store binding (one "
                            + "rooted at `$store`, or at the projected value of a `Store` or a `@Bindable` property) handed on without "
                            + "`.animation()` in types conforming to `View`, `ViewModifier` or a SwiftUI style protocol and in extensions of "
                            + "them (types conforming to `UIViewRepresentable` or `NSViewRepresentable`, and their `Coordinator`, are "
                            + "exempt). Fix: `$store.x.animation()`."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "bindings rooted at `$store` or at a `Store` or `@Bindable` property that views hand on without `.animation()`",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "store binding without animation",
                        at: "Controls/UnanimatedBinding.swift",
                        """
                        struct Row: View {
                          @Bindable var store: StoreOf<Feature>
                          var body: some View { TextField("Key", text: $store.activation.entry) }
                        }
                        """
                    ),
                    .passes(
                        "store binding with animation",
                        at: "Controls/AnimatedBinding.swift",
                        """
                        struct Row: View {
                          @Bindable var store: StoreOf<Feature>
                          var body: some View { TextField("Key", text: $store.activation.entry.animation()) }
                        }
                        """
                    ),
                    .passes(
                        "store binding in a swift-feature view",
                        at: "Controls/AnimatedBindingFeature.swift",
                        """
                        @View(Retrievals.self) struct View {
                          @Bindable var store: Store<Retrievals>
                          var body: some View { TextField("Key", text: $store.entry.animation()) }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
