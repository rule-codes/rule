#if Command
    internal import JSON_Macros

    extension Rule.Source.Report.Commitment {
        @Coded
        package struct Check: Equatable, Sendable {
            package let id: Rule::Rule.Source.Check.ID
            package let controls: [Swift.String]

            package init(id: Rule::Rule.Source.Check.ID, controls: [Swift.String]) {
                self.id = id
                self.controls = controls.sorted()
            }
        }
    }
#endif
