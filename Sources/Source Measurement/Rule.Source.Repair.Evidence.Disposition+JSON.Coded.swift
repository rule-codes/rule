extension Rule.Source.Repair.Evidence.Disposition: JSON.Coded {
    public struct Coder: JSON.Coding {
        public let object = JSON.Object(
            JSON.Member("status", JSON.String()),
            JSON.Member(
                "edits",
                JSON.Optional(JSON.Array(Edit()), nulls: .omitted),
                absent: .some(nil)
            ),
            JSON.Member(
                "reason",
                JSON.Optional(Rule::Rule.Source.Reason.coder, nulls: .omitted),
                absent: .some(nil)
            )
        )

        public init() {}

        public var shape: JSON.Shape { object.shape }

        public func parse(
            _ input: inout JSON.Span.Stream
        ) throws(JSON.Error) -> Rule::Rule.Source.Repair.Evidence.Disposition {
            let (status, edits, reason) = try object.parse(&input)
            switch (status, edits, reason) {
            case ("unchanged", nil, nil): return .unchanged
            case ("edits", let edits?, nil): return .edits(edits)
            case ("refused", nil, let reason?): return .refused(reason)
            default: throw .typeMismatch(expected: "repair disposition", got: status)
            }
        }

        public func serialize(
            _ output: borrowing Rule::Rule.Source.Repair.Evidence.Disposition,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            switch copy output {
            case .unchanged: try object.serialize(("unchanged", nil, nil), into: &buffer)
            case .edits(let edits): try object.serialize(("edits", edits, nil), into: &buffer)
            case .refused(let reason): try object.serialize(("refused", nil, reason), into: &buffer)
            }
        }

        public struct Edit: JSON.Coding {
            public let object = JSON.Object(
                JSON.Member("operation", JSON.String()),
                JSON.Member("path", JSON.Optional(JSON.String(), nulls: .omitted), absent: .some(nil)),
                JSON.Member("from", JSON.Optional(JSON.String(), nulls: .omitted), absent: .some(nil)),
                JSON.Member("to", JSON.Optional(JSON.String(), nulls: .omitted), absent: .some(nil)),
                JSON.Member("contents", JSON.Optional(JSON.String(), nulls: .omitted), absent: .some(nil))
            )

            public init() {}

            public var shape: JSON.Shape { object.shape }

            public func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Repair.Evidence.Edit {
                let (operation, path, from, to, contents) = try object.parse(&input)
                switch (operation, path, from, to, contents) {
                case ("rewrite", let path?, nil, nil, let contents?): return .rewrite(path: path, contents: contents)
                case ("create", let path?, nil, nil, let contents?): return .create(path: path, contents: contents)
                case ("move", nil, let from?, let to?, nil): return .move(from: from, to: to)
                case ("delete", let path?, nil, nil, nil): return .delete(path: path)
                default: throw .typeMismatch(expected: "repair edit", got: operation)
                }
            }

            public func serialize(
                _ output: borrowing Rule::Rule.Source.Repair.Evidence.Edit,
                into buffer: inout [Swift.UInt8]
            ) throws(JSON.Error) {
                switch copy output {
                case .rewrite(let path, let contents):
                    try object.serialize(("rewrite", path, nil, nil, contents), into: &buffer)

                case .create(let path, let contents):
                    try object.serialize(("create", path, nil, nil, contents), into: &buffer)

                case .move(let from, let to):
                    try object.serialize(("move", nil, from, to, nil), into: &buffer)

                case .delete(let path):
                    try object.serialize(("delete", path, nil, nil, nil), into: &buffer)
                }
            }
        }
    }

    public static var coder: Coder { Coder() }
}
