#if Command
    import Git

    extension Rule.Source.Repair.Operation: JSON.Coded {
        package struct Coder: JSON.Coding {
            package let object = JSON.Object(
                JSON.Member("kind", JSON.String()),
                JSON.Member("path", JSON.Optional(JSON.String(), nulls: .omitted), absent: .some(nil)),
                JSON.Member("from", JSON.Optional(JSON.String(), nulls: .omitted), absent: .some(nil)),
                JSON.Member("to", JSON.Optional(JSON.String(), nulls: .omitted), absent: .some(nil)),
                JSON.Member("expected", JSON.Optional(JSON.String(), nulls: .omitted), absent: .some(nil)),
                JSON.Member(
                    "replacement",
                    JSON.Optional(JSON.Array(JSON.Number<Swift.Int>()), nulls: .omitted),
                    absent: .some(nil)
                ),
                JSON.Member(
                    "contents",
                    JSON.Optional(JSON.Array(JSON.Number<Swift.Int>()), nulls: .omitted),
                    absent: .some(nil)
                )
            )

            package init() {}
        }

        package static var coder: Coder { Coder() }
    }

    extension Rule.Source.Repair.Operation.Coder {
        package var shape: JSON.Shape { object.shape }

        package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Repair.Operation {
            let (kind, path, from, to, expected, replacement, contents) = try object.parse(&input)
            let tracked = path.flatMap(Git.Path.init(rawValue:))
            guard path == nil || tracked != nil else { throw .typeMismatch(expected: "repository path", got: path ?? "") }
            switch (kind, tracked, from, to, expected, replacement, contents) {
            case ("rewrite", let path?, nil, nil, let expected?, let replacement?, nil):
                return try .rewrite(path: path, expected: expected, replacement: bytes(replacement))

            case ("create", let path?, nil, nil, nil, nil, let contents?):
                return try .create(path: path, contents: bytes(contents))

            case ("move", nil, let from?, let to?, let expected?, nil, nil):
                return .move(from: from, to: to, expected: expected)

            case ("delete", let path?, nil, nil, let expected?, nil, nil):
                return .delete(path: path, expected: expected)

            default:
                throw .typeMismatch(expected: "repair operation", got: kind)
            }
        }

        package func serialize(
            _ output: borrowing Rule::Rule.Source.Repair.Operation,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            let operation = copy output
            let expected = operation.expected ?? ""
            switch operation.edit {
            case .rewrite(let path, let replacement):
                try object.serialize(
                    ("rewrite", path, nil, nil, expected, replacement.map(Swift.Int.init), nil),
                    into: &buffer
                )

            case .create(let path, let contents):
                try object.serialize(
                    ("create", path, nil, nil, nil, nil, contents.map(Swift.Int.init)),
                    into: &buffer
                )

            case .move(let from, let to):
                try object.serialize(("move", nil, from, to, expected, nil, nil), into: &buffer)

            case .delete(let path):
                try object.serialize(("delete", path, nil, nil, expected, nil, nil), into: &buffer)
            }
        }

        private func bytes(_ integers: [Swift.Int]) throws(JSON.Error) -> [Swift.UInt8] {
            var bytes: [Swift.UInt8] = []
            bytes.reserveCapacity(integers.count)
            for integer in integers {
                guard let byte = Swift.UInt8(exactly: integer) else {
                    throw .typeMismatch(expected: "byte", got: "integer out of range")
                }
                bytes.append(byte)
            }
            return bytes
        }
    }
#endif
