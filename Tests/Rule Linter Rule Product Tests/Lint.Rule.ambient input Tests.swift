#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `ambient input Tests` {
            @Test
            func `each clock, identifier and generator made in a root target is flagged`() {
                let findings = Lint.Rule.`ambient input`.findings(
                    """
                    var generator = SystemRandomNumberGenerator()
                    let clock = ContinuousClock()
                    let id = Foundation.UUID()
                    let pick = [1, 2].randomElement(using: &generator)
                    let at = Date(timeIntervalSince1970: 0)
                    """,
                    at: "Sources/Census Store/Store.swift"
                )
                #expect(findings.count == 3)
            }

            @Test
            func `a test's own input is counted as a note, in a product and in a library`() {
                for rule in [Lint.Rule.`ambient input`, .`ambient input in tests`] {
                    let findings = rule.observation("let now = Date()", at: "Tests/Census Tests/T.swift").findings
                    #expect(findings.map(\.severity) == [.note])
                    #expect(findings.map(\.identifier) == ["ambient input"])
                }
            }

            @Test(arguments: [
                ("let sum = (0..<100).map { _ in Double.random(in: 0...1) }.reduce(0, +); #expect(sum < 100)", 1),
                ("let order = [1, 2].shuffled(); #expect(sort(order) == [1, 2])", 1),
                ("var system = SystemRandomNumberGenerator(); #expect(draw(using: &system) < 6)", 1),
                ("let host = ProcessInfo.processInfo.environment[\"HOST\"] ?? \"localhost\"; #expect(Client(host).answers)", 1),
                ("let number = UInt64.random(in: 0...9); let name = \"scratch-\\(number)\"; write(name)", 0),
                ("let number = UInt64.random(in: 0...9); write(\"scratch-\\(number)\"); #expect(number.isValid)", 1),
                ("let folder = root.appending(path: UUID().uuidString); write(folder)", 0),
                ("let clock = ContinuousClock(); let start = clock.now; #expect(SuspendingClock.now > start)", 0),
                ("#expect(render(PostgreSQL.Math.random(in: 1...6)) == \"random(1, 6)\")", 0),
                ("let nonce = Self.random(12); #expect(seal(nonce).count == 12)", 0),
                ("let path = Environment.read(\"PATH\"); #expect(path != nil)", 0),
                ("guard getenv(\"HOST\") != nil else { return }; #expect(Client().answers)", 0),
            ])
            func `a test's input is judged where it can change the result`(body: Swift::String, count: Swift::Int) {
                let source = "@Test func `runs`() { \(body) }"
                #expect(Lint.Rule.`ambient input in tests`.observation(source, at: "Tests/Census Tests/T.swift").findings.count == count)
            }

            @Test
            func `a value read once and used only as the condition of tests is not judged`() {
                let source = """
                    @Suite struct S {
                        static let enabled = getenv("HOST") != nil
                        @Test(.enabled(if: Self.enabled)) func `runs`() {}
                    }
                    """
                #expect(Lint.Rule.`ambient input in tests`.observation(source, at: "Tests/Census Tests/T.swift").findings.isEmpty)
            }
        }
    }
#endif
