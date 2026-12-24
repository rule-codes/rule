#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `transform then reduce`: Self {
            let library = Lint.Place.Repository("swift-package", kind: "atom")
            let control = Lint.Place.Repository("swift-package", kind: "control")
            return Self(
                "transform then reduce",
                statement: "the transform builds an array that is only reduced at once, and the array is an allocation.",
                reason: "Use `count(where:)`, `first(where:)`, `contains(where:)`, `allSatisfy`, `min(by:)` or `max(by:)` on the "
                    + "source, or put `.lazy` before the transform.",
                basis: .judgement("rule-codes/Issues#106"),
                fix: nil,
                applies: .library,
                check: .detector(
                    sees: "a `count`, `first`, `contains` or other reduction read off a `map`, `filter`, `compactMap` or `flatMap` "
                        + "that is not lazy, `compactMap { … }.first` aside; test and macro targets are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "filter count",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Count.swift", in: library),
                        "func f(_ xs: [Int]) -> Int { xs.filter { $0 > 1 }.count }"
                    ),
                    .breach(
                        "key path contains",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Contains.swift", in: library),
                        "func f(_ xs: [P]) -> Bool { xs.map(\\.id).contains(3) }"
                    ),
                    .passes(
                        "lazy",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Lazy.swift", in: library),
                        "func f(_ xs: [Int]) -> Int? { xs.lazy.map { $0 * 2 }.first }"
                    ),
                    .passes(
                        "lazy chain",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/LazyChain.swift", in: library),
                        "func f(_ xs: [Int]) -> Int? { xs.lazy.filter { $0 > 1 }.map { $0 * 2 }.first }"
                    ),
                    .passes(
                        "compactMap first",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Found.swift", in: library),
                        "func f(_ xs: [String]) -> Int? { xs.compactMap { Int($0) }.first }"
                    ),
                    .passes(
                        "kept",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Kept.swift", in: library),
                        "func f(_ xs: [Int]) -> [Int] { xs.map { $0 * 2 } }"
                    ),
                    .outside(
                        "test target",
                        at: Lint.Place("/workspace/swift-package/Tests/Kernel Tests/Fixture.swift", in: library),
                        "func f(_ xs: [Int]) -> Int { xs.map { $0 }.count }"
                    ),
                    .outside(
                        "macro target",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel Macro Plugin/Derive.swift", in: library),
                        "#if Syntax\nimport SwiftSyntaxMacros\n#endif\nfunc f(_ xs: [Int]) -> Int { xs.map { $0 }.count }"
                    ),
                    .outside(
                        "outside the library layers",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Kernel.swift", in: control),
                        "func f(_ xs: [Int]) -> Int { xs.map { $0 }.count }"
                    ),
                ]
            )
        }
    }
#endif
