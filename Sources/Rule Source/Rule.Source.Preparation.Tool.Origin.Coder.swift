#if Command
    internal import File_System
    package import JSON
    package import Rule
    internal import Source_Profile

    extension Rule.Source.Preparation.Tool.Origin {
        package struct Coder: JSON.Coding {
            package let object = JSON.Object(
                JSON.Member("kind", JSON.String()),
                JSON.Member("asset", JSON.Optional(JSON.String(), nulls: .omitted), absent: .some(nil))
            )

            package init() {}
        }
    }

    extension Rule.Source.Preparation.Tool.Origin.Coder {
        package var shape: JSON.Shape { object.shape }

        package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule.Source.Preparation.Tool.Origin {
            let (kind, asset) = try object.parse(&input)
            switch (kind, asset) {
            case ("published", let asset?): return .published(asset: asset)
            case ("local", nil): return .local
            default: throw .typeMismatch(expected: "published or local source tool origin", got: kind)
            }
        }

        package func serialize(
            _ output: borrowing Rule.Source.Preparation.Tool.Origin,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            switch copy output {
            case .published(let asset): try object.serialize(("published", asset), into: &buffer)
            case .local: try object.serialize(("local", nil), into: &buffer)
            }
        }
    }
#endif
