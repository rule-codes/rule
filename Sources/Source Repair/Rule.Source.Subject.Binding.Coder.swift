extension Rule.Source.Subject.Binding {
    public struct Coder: JSON.Coding {
        public let object = JSON.Object(
            JSON.Member("identity", JSON.String()),
            JSON.Member("digest", JSON.String())
        )

        public init() {}

        public var shape: JSON.Shape { object.shape }

        public func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Subject.Binding {
            let (identity, digest) = try object.parse(&input)
            guard let parsed = NIST.FIPS.`180`.`4`.Digest(hex: digest) else {
                throw .typeMismatch(expected: "lowercase hex digest", got: "other")
            }
            return Rule::Rule.Source.Subject.Binding(identity: identity, digest: parsed)
        }

        public func serialize(
            _ output: borrowing Rule::Rule.Source.Subject.Binding,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            try object.serialize((output.identity, output.digest.hex), into: &buffer)
        }
    }
}
