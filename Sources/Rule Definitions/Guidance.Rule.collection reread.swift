#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `collection reread`: Self {
            Self(
                "collection reread",
                statement: "A `ForEach` row reads its element, never the collection it iterates.",
                reason: nil,
                basis: .judgement(nil),
                fix: "read what the row needs from its element, or store what the rows share in the feature's state.",
                cases: [
                    .init(
                        "reread",
                        "A `ForEach` row reads its element, never the collection it iterates. Here: ‹detail›. This rule checks for the "
                            + "collection a `ForEach(store.xs)` iterates, read again inside its content in types conforming to `View`, "
                            + "`ViewModifier` or a SwiftUI style protocol and in extensions of them (types conforming to "
                            + "`UIViewRepresentable` or `NSViewRepresentable`, and their `Coordinator`, are exempt). Each row then reads the "
                            + "whole collection on every body evaluation. Fix: read what the row needs from its element, or store what the "
                            + "rows share in the feature's state."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "a `ForEach(store.xs)` in a view whose content reads `store.xs` again",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "the collection read again inside its ForEach",
                        at: "Controls/CollectionReread.swift",
                        """
                        struct Panel: View {
                          let store: StoreOf<Monitor>
                          var body: some View {
                            ForEach(store.works) { work in
                              Text(work.title).opacity(store.works.count > 1 ? 1 : 0.5)
                            }
                          }
                        }
                        """
                    ),
                    .passes(
                        "the element, and another collection",
                        at: "Controls/CollectionElement.swift",
                        """
                        struct Panel: View {
                          let store: StoreOf<Monitor>
                          var body: some View {
                            ForEach(store.works) { work in
                              Text(work.title).badge(store.stuck.count)
                            }
                          }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
