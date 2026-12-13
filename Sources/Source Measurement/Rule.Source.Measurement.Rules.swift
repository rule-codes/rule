extension Rule.Source.Measurement {
    package struct Rules: Sendable {
        package let active: [Rule.Source.Check.ID]
        package let applicable: [Rule.Source.Check.ID]

        package init(active: [Rule.Source.Check.ID], applicable: [Rule.Source.Check.ID]) {
            self.active = active
            self.applicable = applicable
        }
    }
}
