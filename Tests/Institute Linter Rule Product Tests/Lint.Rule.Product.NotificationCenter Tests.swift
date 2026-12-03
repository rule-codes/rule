import Institute_Linter_Rule_Product
import Lint
import Testing

@Suite
struct `notification center Tests` {
    @Test
    func `an observer of an own name and a distributed center are flagged, a system observer is not`() {
        let findings = Lint.Rule.`notification center`.findings(
            """
            let token = NotificationCenter.default.addObserver(forName: .surveyChanged, object: nil, queue: .main) { _ in }
            let power = NotificationCenter.default.addObserver(
                forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: nil) { _ in }
            let center = DistributedNotificationCenter.default()
            """,
            at: "Sources/Census Feature/Survey.swift"
        )
        #expect(findings.count == 2)
    }
}
