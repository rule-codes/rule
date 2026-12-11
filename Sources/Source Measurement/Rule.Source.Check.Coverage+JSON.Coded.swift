extension Rule.Source.Check.Coverage: JSON.Coded {
    public struct Coder: JSON.Coding {
        public let object = JSON.Object(
            JSON.Member("status", JSON.String()),
            JSON.Member(
                "reason",
                JSON.Optional(Rule::Rule.Source.Reason.coder, nulls: .omitted),
                absent: .some(nil)
            )
        )

        public init() {}

        public var shape: JSON.Shape { object.shape }

        public func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Check.Coverage {
            let (status, reason) = try object.parse(&input)
            switch (status, reason) {
            case ("measured", nil): return .measured
            case ("unmeasured", let reason?): return .unmeasured(reason)
            default: throw .typeMismatch(expected: "coverage status", got: status)
            }
        }

        public func serialize(
            _ output: borrowing Rule::Rule.Source.Check.Coverage,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            switch copy output {
            case .measured: try object.serialize(("measured", nil), into: &buffer)
            case .unmeasured(let reason): try object.serialize(("unmeasured", reason), into: &buffer)
            }
        }
    }

    public static var coder: Coder { Coder() }
}
