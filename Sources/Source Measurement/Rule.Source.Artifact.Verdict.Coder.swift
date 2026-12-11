extension Rule.Source.Artifact.Verdict {
    public struct Coder: JSON.Coding {
        public let object = JSON.Object(
            JSON.Member("status", JSON.String()),
            JSON.Member(
                "reasons",
                JSON.Optional(JSON.Array(Rule::Rule.Source.Reason.coder), nulls: .omitted),
                absent: .some(nil)
            )
        )

        public init() {}

        public var shape: JSON.Shape { object.shape }

        public func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Artifact.Verdict {
            let (status, reasons) = try object.parse(&input)
            switch (status, reasons) {
            case ("clean", nil): return .clean
            case ("findings", let reasons?) where !reasons.isEmpty: return .findings(reasons)
            case ("unmeasured", let reasons?) where !reasons.isEmpty: return .unmeasured(reasons)
            default: throw .typeMismatch(expected: "artifact verdict", got: status)
            }
        }

        public func serialize(
            _ output: borrowing Rule::Rule.Source.Artifact.Verdict,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            switch copy output {
            case .clean: try object.serialize(("clean", nil), into: &buffer)
            case .findings(let reasons): try object.serialize(("findings", reasons), into: &buffer)
            case .unmeasured(let reasons): try object.serialize(("unmeasured", reasons), into: &buffer)
            }
        }
    }
}
