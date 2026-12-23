#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `append loop without reserve`: Self {
            let library = Lint.Place.Repository("swift-package", kind: "atom")
            let control = Lint.Place.Repository("swift-package", kind: "control")
            return Self(
                "append loop without reserve",
                statement: "an array that grows by `append` in a loop is allocated again each time it outgrows its capacity.",
                reason: "Where the final count is known before the loop, call `reserveCapacity` first, or build the array with "
                    + "`init(unsafeUninitializedCapacity:)` or a fixed-size value.",
                basis: .judgement("rule-codes/Issues#106"),
                fix: nil,
                applies: .library,
                check: .detector(
                    sees: "an empty `var` array appended to in a loop with no `reserveCapacity`; conditional appends, loops that "
                        + "fill several arrays, pack loops and test and macro targets are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "for",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Double.swift", in: library),
                        "func f(_ xs: [Int]) -> [Int] { var out: [Int] = []; for x in xs { out.append(x * 2) }; return out }"
                    ),
                    .breach(
                        "initializer",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Range.swift", in: library),
                        "func f(_ n: Int) -> [Int] { var out = [Int](); var i = 0; while i < n { out.append(i); i += 1 }; return out }"
                    ),
                    .passes(
                        "reserved",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Reserved.swift", in: library),
                        "func f(_ xs: [Int]) -> [Int] { var out: [Int] = []; out.reserveCapacity(xs.count); for x in xs { out.append(x) }; return out }"
                    ),
                    .passes(
                        "outside a loop",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Single.swift", in: library),
                        "func f(_ x: Int) -> [Int] { var out: [Int] = []; out.append(x); return out }"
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
