import Rule
import Testing

@testable import Rule_Command

extension Rule.Application.Sweep.Part {
    @Suite struct Test {
        @Test
        func `an option names one repository or several separated by spaces`() {
            #expect(Rule.Application.Sweep.Part.names(["numeric sqlite", "", "io"]) == ["numeric", "sqlite", "io"])
        }
    }
}
