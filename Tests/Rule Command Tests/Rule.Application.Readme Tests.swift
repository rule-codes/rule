import Command
import Rule
import Rule_CI_Validation
import Testing

@testable import Rule_Command

extension Rule.Application.Readme {
    @Suite struct Test {
        @Test(arguments: Rule.CI.Validation.Readme.Family.allCases)
        func `the help names each family the check knows, with its meaning and how to choose it`(
            _ family: Rule.CI.Validation.Readme.Family
        ) throws {
            let help = Rule.Application.Readme.configuration.discussion
            #expect(help.contains("\n\(family): \(family.meaning). \(family.choice)"))
        }

        @Test func `the families are the letters and the exemption that the inventory may state`() {
            #expect(Rule.CI.Validation.Readme.Family.allCases.map(\.description) == ["A", "C", "E", "F", "G", "vendored-upstream"])
        }
    }
}
