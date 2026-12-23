#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `counter loop iteration`: Self {
            Self(
                "counter loop iteration",
                statement: "`for <name> in 0..<items.count` (or `.reversed()` of it) spells by hand the range that "
                    + "`items.indices` names.",
                reason: "Write `for index in items.indices` when the index is needed, and `for item in items` when only the "
                    + "element is. A range that stands for no collection (`0..<count`, `first...last`), or whose loop does "
                    + "not subscript `items` with its counter, is not reported.",
                basis: .judgement("IMPL-033"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a `for` loop over `0..<items.count`, reversed or not, whose body subscripts `items` with the counter; other "
                        + "ranges are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "range",
                        at: "Sources/Idiom Core/CounterLoop.swift",
                        "func scan(items: [Int]) { for index in 0..<items.count { use(items[index]) } }"
                    ),
                    .passes(
                        "indices",
                        at: "Sources/Idiom Core/IndicesIteration.swift",
                        "func scan(items: [Int]) { for index in items.indices { use(items[index]) } }"
                    ),
                    .passes(
                        "elements",
                        at: "Sources/Idiom Core/ElementIteration.swift",
                        "func scan(items: [Int]) { for item in items { use(item) } }"
                    ),
                    .passes(
                        "plain range",
                        at: "Sources/Idiom Core/PlainRange.swift",
                        "func scan(count: Int) { for layer in 0..<count { use(layer) } }"
                    ),
                    .passes(
                        "run count",
                        at: "Sources/Idiom Core/RunCount.swift",
                        "func run(config: Config) { for _ in 0..<config.iteration.count { measure() } }"
                    ),
                    .breach(
                        "reversed",
                        at: "Sources/Idiom Core/ReversedLoop.swift",
                        "func scan(items: [Int]) { for index in (0..<items.count).reversed() { use(items[index]) } }"
                    ),
                ]
            )
        }
    }
#endif
