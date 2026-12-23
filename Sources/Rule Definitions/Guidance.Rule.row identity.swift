#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `row identity`: Self {
            Self(
                "row identity",
                statement: "A row is known by its element's `id`: no `ForEach(…, id: \\.self)`, and a row's `.tag` is its element's `id`.",
                reason: nil,
                basis: .judgement("S5"),
                fix: "make the element `Identifiable`, and tag the row with `.id`.",
                applies: .always,
                check: .detector(
                    sees: "`ForEach(…, id: \\.self)`, and a `.tag` inside a `ForEach` that is not an `id`, in views",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "self and a tag",
                        at: "Controls/RowIdentity.swift",
                        count: 2,
                        """
                        struct Shelf: View {
                          var body: some View {
                            ForEach(store.titles, id: \\.self) { title in Text(title) }
                            ForEach(store.books) { book in Text(book.title).tag(book.title) }
                          }
                        }
                        """
                    ),
                    .passes(
                        "the row's id",
                        at: "Controls/RowIdentityID.swift",
                        """
                        struct Shelf: View {
                          var body: some View {
                            ForEach(store.books) { book in Text(book.title).tag(book.id) }
                          }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
