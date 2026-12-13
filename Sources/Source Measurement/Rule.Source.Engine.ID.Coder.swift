extension Rule.Source.Engine.ID {
    public struct Coder: JSON.Coding {
        public init() {}
    }
}

extension Rule.Source.Engine.ID.Coder {
    public var shape: JSON.Shape { .string }

    public func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Engine.ID {
        Rule::Rule.Source.Engine.ID(try JSON.String().parse(&input))
    }

    public func serialize(_ output: borrowing Rule::Rule.Source.Engine.ID, into buffer: inout [Swift.UInt8]) throws(JSON.Error) {
        try JSON.String().serialize(output.token, into: &buffer)
    }
}
