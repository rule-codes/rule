#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `array of utf8 view`: Self {
            let library = Lint.Place.Repository("swift-package", kind: "atom")
            let control = Lint.Place.Repository("swift-package", kind: "control")
            return Self(
                "array of utf8 view",
                statement: "copying a string's UTF-8 view into an array is an allocation.",
                reason: "Iterate `utf8` itself, or read its `span`.",
                basis: .judgement("rule-codes/Issues#106"),
                fix: nil,
                applies: .library,
                check: .detector(
                    sees: "an array initializer whose only argument is a `utf8` view; test and macro targets are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "named",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Copy.swift", in: library),
                        "func f(_ text: String) -> Int { Array(text.utf8).count }"
                    ),
                    .breach(
                        "bracket",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Bytes.swift", in: library),
                        "func f(_ text: String) -> [UInt8] { [UInt8](text.utf8) }"
                    ),
                    .passes(
                        "iterated",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Sum.swift", in: library),
                        "func f(_ text: String) -> Int { var n = 0; for b in text.utf8 { n &+= Int(b) }; return n }"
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
