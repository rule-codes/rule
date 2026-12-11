public import JSON
public import Rule
public import Source_Repair

extension Rule.Source.Preparation {
    public enum Binding: Sendable, Equatable {
        case package(Rule::Rule.Source.Subject.Binding)
    }
}

extension Rule.Source.Preparation.Binding: JSON.Coded {
    public struct Coder: JSON.Coding {
        public let object = JSON.Object(
            JSON.Member("kind", JSON.String()),
            JSON.Member("subject", Rule::Rule.Source.Subject.Binding.coder)
        )

        public init() {}

        public var shape: JSON.Shape { object.shape }

        public func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule.Source.Preparation.Binding {
            let (kind, subject) = try object.parse(&input)
            guard kind == "package" else {
                throw .typeMismatch(expected: "package source binding", got: kind)
            }
            return .package(subject)
        }

        public func serialize(
            _ output: borrowing Rule.Source.Preparation.Binding,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            switch copy output {
            case .package(let subject): try object.serialize(("package", subject), into: &buffer)
            }
        }
    }

    public static var coder: Coder { Coder() }
}
