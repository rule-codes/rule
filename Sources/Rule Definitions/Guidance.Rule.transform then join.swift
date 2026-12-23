#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `transform then join`: Self {
            let library = Lint.Place.Repository("swift-package", kind: "atom")
            let control = Lint.Place.Repository("swift-package", kind: "control")
            return Self(
                "transform then join",
                statement: "the transform builds an array of values only to join them into one, and each value and the array are "
                    + "allocations.",
                reason: "This is a sign of a design: a serializer that returns a new value. Writing into an output the caller "
                    + "owns has neither.",
                basis: .judgement("rule-codes/Issues#106"),
                fix: nil,
                applies: .library,
                check: .detector(
                    sees: "a `joined` call on a `map`, `compactMap` or `flatMap`; test and macro targets are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "description",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/List.swift", in: library),
                        "func f(_ xs: [Int]) -> String { xs.map { $0.description }.joined(separator: \", \") }"
                    ),
                    .passes(
                        "plain",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Joined.swift", in: library),
                        "func f(_ xs: [String]) -> String { xs.joined(separator: \", \") }"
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
