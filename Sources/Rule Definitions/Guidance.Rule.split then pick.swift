#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `split then pick`: Self {
            let library = Lint.Place.Repository("swift-package", kind: "atom")
            let control = Lint.Place.Repository("swift-package", kind: "control")
            return Self(
                "split then pick",
                statement: "splitting builds an array of every part to read one part or their number.",
                reason: "Find the separator with `firstIndex(of:)` or `lastIndex(of:)`, or count it with `count(where:)`.",
                basis: .judgement("rule-codes/Issues#106"),
                fix: nil,
                applies: .library,
                check: .detector(
                    sees: "`first`, `last`, `count` or a subscript read off `split` or `components`; test and macro targets are "
                        + "passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "first",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Head.swift", in: library),
                        "func f(_ s: Substring) -> Substring? { s.split(separator: \":\").first }"
                    ),
                    .breach(
                        "subscript",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Second.swift", in: library),
                        "func f(_ s: Substring) -> Substring { s.split(separator: \".\")[1] }"
                    ),
                    .breach(
                        "count",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Words.swift", in: library),
                        "func f(_ s: Substring) -> Int { s.split(separator: \" \").count }"
                    ),
                    .passes(
                        "kept",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Parts.swift", in: library),
                        "func f(_ s: Substring) -> [Substring] { s.split(separator: \" \") }"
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
