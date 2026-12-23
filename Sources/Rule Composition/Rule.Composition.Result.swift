#if Command
    package import JSON
    internal import Package_Manager
    package import Package_Manager_Model
    package import Rule

    extension Rule.Composition {
        package struct Result: Swift.Sendable, Swift.Equatable {
            package var name: Package.Name
            package var sha: Swift.String
            package var platform: Swift.String
            package var state: State
            package var detail: Swift.String
            package var tests: Swift.Int?

            package init(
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
        package static var coder: Coder { Coder() }
    }

    extension Rule.Composition.Result.Coder {
        package var shape: JSON.Shape { object.shape }

        package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule.Composition.Result {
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

        package func serialize(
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
#endif
