#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `standard sequence forEach`: Self {
            Self(
                "standard sequence forEach",
                statement: "`forEach` over a sequence of the standard library (a range, a literal, `zip`, `stride`, "
                    + "`enumerated()` and their chains) is a `for` loop: write `for element in sequence { … }`.",
                reason: "A call to a `forEach` the fleet declares, on a borrowed, noncopyable or non-escapable container, is "
                    + "not reported.",
                basis: .judgement(nil),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a statement that calls `forEach` with a closure on a range, a literal, `zip`, `stride` or a chain on them "
                        + "and can be written as a loop; other receivers are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "range",
                        at: "Sources/Idiom Core/RangeForEach.swift",
                        "func scan(count: Int) { (0..<count).forEach { use($0) } }"
                    ),
                    .breach(
                        "zip",
                        at: "Sources/Idiom Core/ZipForEach.swift",
                        "func scan(a: [Int], b: [Int]) { zip(a, b).forEach { x, y in use(x, y) } }"
                    ),
                    .passes(
                        "own container",
                        at: "Sources/Idiom Core/OwnForEach.swift",
                        "func scan(header: Header) { header.bitmap.ones.forEach { use($0) } }"
                    ),
                    .passes(
                        "loop",
                        at: "Sources/Idiom Core/RangeLoop.swift",
                        "func scan(count: Int) { for index in 0..<count { use(index) } }"
                    ),
                ]
            )
        }
    }
#endif
