#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `array of literal count`: Self {
            let library = Lint.Place.Repository("swift-package", kind: "atom")
            let control = Lint.Place.Repository("swift-package", kind: "control")
            return Self(
                "array of literal count",
                statement: "an array of a size known when the code is written is an allocation each time it is made.",
                reason: "Use an `InlineArray` of that size; a constant table becomes a static value.",
                basis: .judgement("rule-codes/Issues#106"),
                fix: nil,
                applies: .library,
                check: .detector(
                    sees: "an array made with `repeating:` and a `count:` written as an integer literal; test and macro targets are "
                        + "passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "bracket",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Schedule.swift", in: library),
                        "func f() -> UInt32 { var w = [UInt32](repeating: 0, count: 80); w[0] = 1; return w[0] }"
                    ),
                    .breach(
                        "named",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Table.swift", in: library),
                        "let table = Array(repeating: UInt8(0xFF), count: 256)"
                    ),
                    .passes(
                        "variable",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Buffer.swift", in: library),
                        "func f(_ n: Int) -> [Int] { [Int](repeating: 0, count: n) }"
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
