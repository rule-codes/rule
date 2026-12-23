#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `state identity`: Self {
            Self(
                "state identity",
                statement: "A view's `.id(_:)` takes a literal or a static member, never state.",
                reason: nil,
                basis: .judgement("S5"),
                fix: "drop the `.id`, or use a literal or static member; let `ForEach` identity follow each row's own `id`.",
                cases: [
                    .init(
                        "state",
                        "A view's `.id(_:)` takes a literal or a static member, never state. Here: ‹detail›. This rule checks "
                            + "`.id(_:)` whose argument is neither a literal nor a static member, in types conforming to `View`, "
                            + "`ViewModifier` or a SwiftUI style protocol and in extensions of them (types conforming to "
                            + "`UIViewRepresentable` or `NSViewRepresentable`, and their `Coordinator`, are exempt). Identity driven by "
                            + "state discards the view's identity on every change, so rows cannot move and transitions replay. Fix: drop the "
                            + "`.id`, or use a literal or static member; let `ForEach` identity follow each row's own `id`."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "`.id(_:)` in views whose argument is neither a literal nor a static member",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "driven by state",
                        at: "Controls/StateIdentity.swift",
                        """
                        struct Detail: View {
                          let store: StoreOf<Feature>
                          var body: some View { Text(store.title).id(store.document) }
                        }
                        """
                    ),
                    .passes(
                        "static member",
                        at: "Controls/StateIdentityStatic.swift",
                        """
                        struct Detail: View {
                          var body: some View { Text("A").id(Anchor.top).id("header").id(.bottom) }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
