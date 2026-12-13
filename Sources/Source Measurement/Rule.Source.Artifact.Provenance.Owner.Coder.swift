extension Rule.Source.Artifact.Provenance.Owner {
    public struct Coder: JSON.Coding {
        public init() {}
    }
}

extension Rule.Source.Artifact.Provenance.Owner.Coder {
    public var shape: JSON.Shape { .string }

    public func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Artifact.Provenance.Owner {
        Rule::Rule.Source.Artifact.Provenance.Owner(try JSON.String().parse(&input))
    }

    public func serialize(_ output: borrowing Rule::Rule.Source.Artifact.Provenance.Owner, into buffer: inout [Swift.UInt8]) throws(JSON.Error) {
        try JSON.String().serialize(output.identity, into: &buffer)
    }
}
