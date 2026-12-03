public import Institute_Model
public import JSON
public import Package_Manager

extension Institute.Composition {
    /// What a run of the composition found for one member: one line of JSON in `results.jsonl`.
    ///
    /// The keys are those the fleet sweep's record reads: `name`, `sha`, `platform`, `state`, `detail` (the first
    /// error, or why there is none) and `tests` (the number of tests that ran, or `null` when none ran).
    public struct Result: Swift.Sendable, Swift.Equatable {
        public var name: Package.Name
        /// The commit of the member's checkout, or empty when the checkout is not a Git checkout.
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

extension Institute.Composition.Result: JSON.Serializable {
    public static func serialize(_ value: Self) -> JSON {
        .object([
            ("name", .string("\(value.name)")),
            ("sha", .string(value.sha)),
            ("platform", .string(value.platform)),
            ("state", .string(value.state.rawValue)),
            ("detail", .string(value.detail)),
            ("tests", value.tests.map { .number($0) } ?? nil),
        ])
    }

    public static func deserialize(_ json: JSON) throws(JSON.Error) -> Self {
        guard let object = json.dictionary else {
            throw .typeMismatch(expected: "object", got: "non-object")
        }
        func text(_ key: Swift.String) throws(JSON.Error) -> Swift.String {
            guard let value = Swift.String(object[key]) else { throw .missingKey(key) }
            return value
        }
        guard let state = State(rawValue: try text("state")) else {
            throw .typeMismatch(expected: "a state", got: try text("state"))
        }
        return .init(
            name: .init(_unchecked: try text("name")),
            sha: try text("sha"),
            platform: try text("platform"),
            state: state,
            detail: try text("detail"),
            tests: object["tests"].flatMap { Swift.Int($0) }
        )
    }
}
