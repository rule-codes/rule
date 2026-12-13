extension Rule.Source.Artifact.Digest {
    public struct Coder: JSON.Coding {
        public init() {}
    }
}

extension Rule.Source.Artifact.Digest.Coder {
    public var shape: JSON.Shape { .string }

    public func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Artifact.Digest {
        Rule::Rule.Source.Artifact.Digest(try JSON.String().parse(&input))
    }

    public func serialize(_ output: borrowing Rule::Rule.Source.Artifact.Digest, into buffer: inout [Swift.UInt8]) throws(JSON.Error) {
        try JSON.String().serialize(output.hex, into: &buffer)
    }
}
