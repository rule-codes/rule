import JSON
import Rule
import Testing

@testable import Rule_Command

extension Rule.Application.Sweep.Part {
    @Suite struct Test {
        @Test
        func `an option names one repository or several separated by spaces`() {
            #expect(Rule.Application.Sweep.Part.names(["numeric sqlite", "", "io"]) == ["numeric", "sqlite", "io"])
        }

        @Test
        func `the compile time of a tested repository's modules is a line of measures`() throws {
            let compiled = try [
                #"{"name": "lens", "modules": [{"module": "Lens", "milliseconds": 1555}]}"#,
                #"{"name": "prism", "modules": [{"module": "Prism", "milliseconds": 9}]}"#,
                #"{"name": "empty", "modules": []}"#,
            ].map { try JSON.parse($0) }
            let lines = Rule.Application.Sweep.Part.Run.measures(
                compiled,
                of: ["lens", "empty"],
                at: ["lens": .init(sha: "a1", owner: "stack"), "prism": .init(sha: "b1"), "empty": .init(sha: "c1")]
            )
            #expect(
                lines.map { $0.serialize() } == [
                    #"{"owner":"stack","name":"lens","sha":"a1","measures":[{"suite":"Lens","metric":"compile","value":1555}]}"#
                ]
            )
        }
    }
}
