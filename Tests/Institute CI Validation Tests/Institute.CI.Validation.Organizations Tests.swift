import Institute_Model
import Testing

@testable import Institute_CI_Validation

/// The branch-pin rule judges dependencies on rule-codes, the one organization of the fleet.
@Suite struct `Institute.CI.Validation organizations` {
    @Test func `branch pins judge rule-codes`() {
        let names = Institute.CI.Validation.BranchPins().organizations.names
        #expect(names == ["rule-codes"])
        #expect(!names.contains("swift-atoms"))
    }
}
