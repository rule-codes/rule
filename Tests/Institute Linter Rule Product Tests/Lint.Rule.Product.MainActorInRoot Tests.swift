import Institute_Linter_Rule_Product
import Lint
import Testing

@Suite
struct `main actor in root Tests` {
    @Test
    func `MainActor on a function, a property and a closure in a root target is flagged`() {
        let findings = Lint.Rule.`main actor in root`.findings(
            """
            struct Survey {
                @MainActor func open() {}
                @MainActor var title: String { "" }
                let run: @MainActor () -> Void
            }
            """,
            at: "Sources/Census Feature/Survey.swift"
        )
        #expect(findings.count == 3)
    }

    @Test
    func `an app leaf's SwiftUI target in the root's folder is exempt`() {
        let observation = Lint.Rule.`main actor in root`.observation(
            "@MainActor struct SurveyView {}",
            at: "Sources/Census SwiftUI/SurveyView.swift"
        )
        #expect(observation.applicability == .inapplicable)
    }
}
