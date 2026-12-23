#if Command
    extension Rule.Source.Repair.Capability: JSON.Coded {
        package struct Coder: JSON.Coding {
            package let object = JSON.Object(
                JSON.Member("state", JSON.String()),
                JSON.Member(
                    "reason",
                    JSON.Optional(Rule::Rule.Source.Reason.coder, nulls: .omitted),
                    absent: .some(nil)
                )
            )

            package init() {}
        }

        package static var coder: Coder { Coder() }
    }

    extension Rule.Source.Repair.Capability.Coder {
        package var shape: JSON.Shape { object.shape }

        package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Repair.Capability {
            let (state, reason) = try object.parse(&input)
            switch (state, reason) {
            case ("automatic", nil): return .automatic
            case ("guarded", nil): return .guarded
            case ("transactional", nil): return .transactional
            case ("unavailable", let reason?): return .unavailable(reason)
            default: throw .typeMismatch(expected: "repair capability", got: state)
            }
        }

        package func serialize(
            _ output: borrowing Rule::Rule.Source.Repair.Capability,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            switch copy output {
            case .automatic: try object.serialize(("automatic", nil), into: &buffer)
            case .guarded: try object.serialize(("guarded", nil), into: &buffer)
            case .transactional: try object.serialize(("transactional", nil), into: &buffer)
            case .unavailable(let reason): try object.serialize(("unavailable", reason), into: &buffer)
            }
        }
    }
#endif
