#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `sort then extreme`: Self {
            let library = Lint.Place.Repository("swift-package", kind: "atom")
            let control = Lint.Place.Repository("swift-package", kind: "control")
            return Self(
                "sort then extreme",
                statement: "sorting builds a new array to read one end of it.",
                reason: "Use `min()` or `max()`, or `min(by:)` or `max(by:)` with the same order.",
                basis: .judgement("rule-codes/Issues#106"),
                fix: nil,
                applies: .library,
                check: .detector(
                    sees: "`first` or `last` read off `sorted()` or `sorted(by:)`; test and macro targets are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "first",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Least.swift", in: library),
                        "func f(_ xs: [Int]) -> Int? { xs.sorted().first }"
                    ),
                    .breach(
                        "by last",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Greatest.swift", in: library),
                        "func f(_ xs: [Int]) -> Int? { xs.sorted(by: >).last }"
                    ),
                    .passes(
                        "kept",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Sorted.swift", in: library),
                        "func f(_ xs: [Int]) -> [Int] { xs.sorted() }"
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
