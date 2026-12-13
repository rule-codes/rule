extension Rule.Source.Profile.Digest {
    public struct Coder: JSON.Coding {
        public init() {}
    }
}

extension Rule.Source.Profile.Digest.Coder {
    public var shape: JSON.Shape { .string }

    public func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Profile.Digest {
        Rule::Rule.Source.Profile.Digest(try JSON.String().parse(&input))
    }

    public func serialize(_ output: borrowing Rule::Rule.Source.Profile.Digest, into buffer: inout [Swift.UInt8]) throws(JSON.Error) {
        try JSON.String().serialize(output.hex, into: &buffer)
    }
}
