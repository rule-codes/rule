extension Rule.Source.Artifact.Purpose.Control.Expectation {
    public struct Coder: JSON.Coding {
        public let object = JSON.Object(
            JSON.Member("status", JSON.String()),
            JSON.Member("count", JSON.Optional(JSON.Number<Swift.Int>(), nulls: .omitted), absent: .some(nil))
        )

        public init() {}

        public var shape: JSON.Shape { object.shape }

        public func parse(
            _ input: inout JSON.Span.Stream
        ) throws(JSON.Error) -> Rule::Rule.Source.Artifact.Purpose.Control.Expectation {
            let (status, count) = try object.parse(&input)
            switch (status, count) {
            case ("clean", nil): return .clean
            case ("findings", let count?): return .findings(count)
            default: throw .typeMismatch(expected: "control expectation", got: status)
            }
        }

        public func serialize(
            _ output: borrowing Rule::Rule.Source.Artifact.Purpose.Control.Expectation,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            switch copy output {
            case .clean: try object.serialize(("clean", nil), into: &buffer)
            case .findings(let count): try object.serialize(("findings", count), into: &buffer)
            }
        }
    }
}
