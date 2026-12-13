extension Rule.Source.Artifact.Schema {
    public struct Coder: JSON.Coding {
        public init() {}
    }
}

extension Rule.Source.Artifact.Schema.Coder {
    public var shape: JSON.Shape { .string }

    public func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Artifact.Schema {
        Rule::Rule.Source.Artifact.Schema(try JSON.String().parse(&input))
    }

    public func serialize(_ output: borrowing Rule::Rule.Source.Artifact.Schema, into buffer: inout [Swift.UInt8]) throws(JSON.Error) {
        try JSON.String().serialize(output.token, into: &buffer)
    }
}
