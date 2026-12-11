public import JSON
public import Package_Manager
public import Rule

extension Rule.Composition {
    public struct Result: Swift.Sendable, Swift.Equatable {
        public var name: Package.Name
        public var sha: Swift.String
        public var platform: Swift.String
        public var state: State
        public var detail: Swift.String
        public var tests: Swift.Int?

        public init(
            name: Package.Name,
            sha: Swift.String,
            platform: Swift.String,
            state: State,
            detail: Swift.String,
            tests: Swift.Int? = nil
        ) {
            self.name = name
            self.sha = sha
            self.platform = platform
            self.state = state
            self.detail = detail
            self.tests = tests
        }
    }
}

extension Rule.Composition.Result: JSON.Coded {
    public struct Coder: JSON.Coding {
        public let object = JSON.Object(
            JSON.Member("name", JSON.String()),
            JSON.Member("sha", JSON.String()),
            JSON.Member("platform", JSON.String()),
            JSON.Member("state", JSON.String()),
            JSON.Member("detail", JSON.String()),
            JSON.Member("tests", JSON.Optional(JSON.Number<Swift.Int>()), absent: .some(nil))
        )

        public init() {}

        public var shape: JSON.Shape { object.shape }

        public func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule.Composition.Result {
            let (name, sha, platform, state, detail, tests) = try object.parse(&input)
            guard let state = Rule.Composition.Result.State(rawValue: state) else {
                throw .typeMismatch(expected: "a state", got: state)
            }
            return Rule.Composition.Result(
                name: .init(_unchecked: name),
                sha: sha,
                platform: platform,
                state: state,
                detail: detail,
                tests: tests
            )
        }

        public func serialize(
            _ output: borrowing Rule.Composition.Result,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            let result = copy output
            try object.serialize(
                ("\(result.name)", result.sha, result.platform, result.state.rawValue, result.detail, result.tests),
                into: &buffer
            )
        }
    }

    public static var coder: Coder { Coder() }
}
