public import Lint_Place

extension Guidance.Rule<Lint.Place> {
    public static var `offset page`: Self {
        Self(
            "offset page",
            statement: "A page starts after the last row of the page before, not at an offset.",
            reason: "The database reads and drops every row before an offset, so each page costs more than the one before "
                + "it, and a row that arrives in between is shown twice or not at all.",
            basis: .link("https://sqlite.org/rowvalue.html#scrolling_window_queries"),
            fix: "keep the same order and ask for one row more: `Record.all.after(last).order { ($0.at, $0.id) "
                + "}.limit(limit + 1)`, where the extra row says that more follow.",
            applies: .not(.tests),
            check: .detector(
                sees: "an `.offset(…)` that takes a value which is no literal, in a chain with a `.limit(…)` other than 1",
                repair: .cheap
            ),
            examples: [
                .breach(
                    "after a limit",
                    at: "Sources/Controls SQL/Page.swift",
                    """
                    let page = Item.order { $0.id }.limit(size).offset(skip)
                    """
                ),
                .passes(
                    "after a row",
                    at: "Sources/Controls SQL/After.swift",
                    """
                    let page = Item.where { $0.id > last }.order { $0.id }.limit(size + 1)
                    """
                ),
                .passes(
                    "of one row",
                    at: "Sources/Controls SQL/Third.swift",
                    """
                    let third = Item.order { $0.id }.limit(1).offset(place)
                    """
                ),
                .passes(
                    "in a view",
                    at: "Sources/Controls SwiftUI/Moved.swift",
                    """
                    let moved = Text(title).lineLimit(2).offset(drag)
                    """
                ),
                .outside(
                    "in a test file",
                    at: "Tests/Controls Store Tests/Page Tests.swift",
                    """
                    let page = Item.order { $0.id }.limit(size).offset(skip)
                    """
                ),
            ]
        )
    }
}
