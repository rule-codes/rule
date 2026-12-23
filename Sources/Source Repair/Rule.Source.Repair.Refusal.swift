#if Command
    extension Rule.Source.Repair {
        package struct Refusal: Sendable {
            package let reason: Rule::Rule.Source.Reason

            package init(_ reason: Rule::Rule.Source.Reason) { self.reason = reason }
        }
    }

    extension Rule.Source.Repair.Refusal: JSON.Coded {

        package static var coder: Coder { Coder() }
    }
#endif
