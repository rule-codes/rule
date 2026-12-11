internal import JSON_Macros

extension Rule.Source.Report.Commitment {
    @Coded
    public struct Check: Equatable, Sendable {
        public let id: Rule::Rule.Source.Check.ID
        public let controls: [Swift.String]

        public init(id: Rule::Rule.Source.Check.ID, controls: [Swift.String]) {
            self.id = id
            self.controls = controls.sorted()
        }
    }
}
