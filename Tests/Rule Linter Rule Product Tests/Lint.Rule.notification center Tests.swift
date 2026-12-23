#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `notification center Tests` {
            @Test
            func `an adapter's observer of an own name and a distributed center are flagged, its system observer is not`() {
                let findings = Lint.Rule.`notification center`.findings(
                    """
                    let token = NotificationCenter.default.addObserver(forName: .surveyChanged, object: nil, queue: .main) { _ in }
                    let power = NotificationCenter.default.addObserver(
                        forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: nil) { _ in }
                    let center = DistributedNotificationCenter.default()
                    """,
                    at: "Sources/Census Power/Power.swift"
                )
                #expect(findings.count == 2)
            }

            @Test
            func `a feature observing a system notification is flagged`() {
                let findings = Lint.Rule.`notification center`.findings(
                    "let token = NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, "
                        + "object: nil, queue: nil) { _ in }",
                    at: "Sources/Census Feature/Survey.swift"
                )
                #expect(findings.count == 1)
            }
        }
    }
#endif
