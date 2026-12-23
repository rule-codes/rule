#if Command
    extension Rule.Source.Repair {
        package struct Proposal: Sendable {
            package let edits: [Edit]
            package let refusals: [Rule::Rule.Source.Reason]

            package init(edits: [Edit], refusals: [Rule::Rule.Source.Reason] = []) {
                self.edits = edits
                self.refusals = refusals
            }
        }
    }
#endif
