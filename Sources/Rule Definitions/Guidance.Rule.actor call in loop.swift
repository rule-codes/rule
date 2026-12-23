#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `actor call in loop`: Self {
            let library = Lint.Place.Repository("swift-package", kind: "atom")
            let control = Lint.Place.Repository("swift-package", kind: "control")
            return Self(
                "actor call in loop",
                statement: "a loop that awaits a method of the same actor hops onto it on each pass, and back.",
                reason: "Where the passes need nothing between them from another executor, lend the actor to the loop instead: "
                    + "one isolated method, or a body that takes `isolated` the actor, makes one hop for all of them.",
                basis: .judgement("rule-codes/Issues#138"),
                fix: nil,
                applies: .library,
                check: .detector(
                    sees: "an `await` in a loop on a value of an actor declared in the file; values bound in the loop, "
                        + "`nonisolated` members, closures and test and macro targets are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "for",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Counter.swift", in: library),
                        "actor Counter { var n = 0; func bump() { n += 1 } }\nfunc f(_ c: Counter) async { for _ in 0..<10 { await c.bump() } }"
                    ),
                    .breach(
                        "made here",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Made.swift", in: library),
                        "actor Counter { var n = 0; func bump() { n += 1 } }\nfunc f() async { let c = Counter(); var i = 0; while i < 3 { await c.bump(); await c.bump(); i += 1 } }"
                    ),
                    .passes(
                        "lent",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Lent.swift", in: library),
                        "actor Counter { var n = 0; func bump() { n += 1 }; func run(_ k: Int) { for _ in 0..<k { bump() } } }\nfunc f(_ c: Counter) async { await c.run(10) }"
                    ),
                    .breach(
                        "stored property",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Driver.swift", in: library),
                        "actor Loop { func step() {} }\nstruct Driver { let loop: Loop; func run() async { for _ in 0..<4 { await self.loop.step() } } }"
                    ),
                    .breach(
                        "property read",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Read.swift", in: library),
                        "actor Counter { var n = 0 }\nfunc f(_ c: Counter) async -> Int { var s = 0; for _ in 0..<4 { s += await c.n }; return s }"
                    ),
                    .passes(
                        "each its own",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Each.swift", in: library),
                        "actor Counter { func bump() {} }\nfunc f(_ cs: [Counter], _ c: Counter) async { "
                            + "for c in cs { await c.bump() }; for _ in 0..<2 { let d = Counter(); await d.bump() } }"
                    ),
                    .passes(
                        "child task",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Group.swift", in: library),
                        "actor Counter { func bump() {} }\nfunc f(_ c: Counter) async { await withTaskGroup(of: Void.self) { g in for _ in 0..<4 { g.addTask { await c.bump() } } } }"
                    ),
                    .passes(
                        "nonisolated",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Label.swift", in: library),
                        "actor Counter { nonisolated func label() async -> String { \"c\" } }\nfunc f(_ c: Counter) async { for _ in 0..<4 { _ = await c.label() } }"
                    ),
                    .passes(
                        "not an actor",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Channel.swift", in: library),
                        "struct Channel { func receive() async -> Int { 0 } }\nfunc f(_ c: Channel) async { for _ in 0..<10 { _ = await c.receive() } }"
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
