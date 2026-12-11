extension Rule.Source.Repair.Postcondition {
    public struct Coder: JSON.Coding {
        public let object = JSON.Object(
            JSON.Member("state", JSON.String()),
            JSON.Member("path", JSON.String()),
            JSON.Member("digest", JSON.Optional(JSON.String(), nulls: .omitted), absent: .some(nil))
        )

        public init() {}

        public var shape: JSON.Shape { object.shape }

        public func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Repair.Postcondition {
            let (state, path, digest) = try object.parse(&input)
            switch (state, digest) {
            case ("file", let digest?): return .file(path: path, digest: digest)
            case ("absent", nil): return .absent(path: path)
            default: throw .typeMismatch(expected: "postcondition state", got: state)
            }
        }

        public func serialize(
            _ output: borrowing Rule::Rule.Source.Repair.Postcondition,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            switch copy output {
            case .file(let path, let digest): try object.serialize(("file", path, digest), into: &buffer)
            case .absent(let path): try object.serialize(("absent", path, nil), into: &buffer)
            }
        }
    }
}
