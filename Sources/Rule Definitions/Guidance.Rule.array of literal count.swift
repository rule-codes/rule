#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `array of literal count`: Self {
            let library = Lint.Place.Repository("swift-package", kind: "atom")
            let control = Lint.Place.Repository("swift-package", kind: "control")
            return Self(
                "array of literal count",
                statement: "a small array of a size written in the code costs an allocation each time it is made, which an array that never "
                    + "leaves its function can avoid.",
                reason: "Use an `InlineArray` of that size, and pass it on as a `Span` (`values.span`): handed over by value, it can be "
                    + "copied at every call. Keep the array above 128 elements or 1,024 bytes, where filling and reading it costs far more "
                    + "than the allocation.",
                basis: .judgement("rule-codes/Issues#106"),
                fix: nil,
                applies: .library,
                check: .detector(
                    sees: "an array made inside a function with `repeating:` and a literal `count:` of at most 128, and at most 1,024 bytes "
                        + "where the element type shows its size, that the function only reads and writes by index, loops over, or lends "
                        + "as a span or buffer; an array that is returned, stored or handed to a function as an array, a static or global "
                        + "value, and test and macro targets are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "bracket",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Schedule.swift", in: library),
                        "func f() -> UInt32 { var w = [UInt32](repeating: 0, count: 80); w[0] = 1; return w[0] }"
                    ),
                    .breach(
                        "lent as a buffer",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Table.swift", in: library),
                        "func f() { let row = Array(repeating: UInt8(0xFF), count: 16); row.withUnsafeBufferPointer { send($0) } }"
                    ),
                    .passes(
                        "made once",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Table.swift", in: library),
                        "let table = Array(repeating: UInt8(0xFF), count: 128)"
                    ),
                    .passes(
                        "returned",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Matrix.swift", in: library),
                        "func f() -> [Double] { var m = [Double](repeating: 0, count: 16); m[0] = 1; return m }"
                    ),
                    .passes(
                        "handed to a function",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Matrix.swift", in: library),
                        "func f() -> Double { var m = [Double](repeating: 0, count: 16); m[0] = 1; return trace(m) }"
                    ),
                    .passes(
                        "too large",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Schedule.swift", in: library),
                        "func f() -> UInt8 { var w = [UInt8](repeating: 0, count: 256); w[0] = 1; return w[0] }"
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
