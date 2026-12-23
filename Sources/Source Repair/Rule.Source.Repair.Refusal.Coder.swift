#if Command
    extension Rule.Source.Repair.Refusal {
        package struct Coder: JSON.Coding {
            package init() {}
        }
    }

    extension Rule.Source.Repair.Refusal.Coder {
        package var shape: JSON.Shape { Rule::Rule.Source.Reason.coder.shape }

        package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Repair.Refusal {
            Rule::Rule.Source.Repair.Refusal(try Rule::Rule.Source.Reason.coder.parse(&input))
        }

        package func serialize(
            _ output: borrowing Rule::Rule.Source.Repair.Refusal,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            try Rule::Rule.Source.Reason.coder.serialize(output.reason, into: &buffer)
        }
    }
#endif
