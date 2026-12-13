extension Rule.Source.Repair.Refusal {
    public struct Coder: JSON.Coding {
        public init() {}
    }
}

extension Rule.Source.Repair.Refusal.Coder {
    public var shape: JSON.Shape { Rule::Rule.Source.Reason.coder.shape }

    public func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Repair.Refusal {
        Rule::Rule.Source.Repair.Refusal(try Rule::Rule.Source.Reason.coder.parse(&input))
    }

    public func serialize(
        _ output: borrowing Rule::Rule.Source.Repair.Refusal,
        into buffer: inout [Swift.UInt8]
    ) throws(JSON.Error) {
        try Rule::Rule.Source.Reason.coder.serialize(output.reason, into: &buffer)
    }
}
