#if Command
    extension Rule.Source.Engine.ID {
        package struct Coder: JSON.Coding {
            package init() {}
        }
    }

    extension Rule.Source.Engine.ID.Coder {
        package var shape: JSON.Shape { .string }

        package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Engine.ID {
            Rule::Rule.Source.Engine.ID(try JSON.String().parse(&input))
        }

        package func serialize(_ output: borrowing Rule::Rule.Source.Engine.ID, into buffer: inout [Swift.UInt8]) throws(JSON.Error) {
            try JSON.String().serialize(output.token, into: &buffer)
        }
    }
#endif
