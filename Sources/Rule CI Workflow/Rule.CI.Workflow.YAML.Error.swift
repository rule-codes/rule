#if Command
    internal import Rule

    extension Rule.CI.Workflow.YAML {
        package enum Error: Swift.Error, Sendable, Equatable {
            case unsupported(line: Int, construct: String)
        }
    }

    extension Rule.CI.Workflow.YAML.Error {

        package var message: String {
            switch self {
            case .unsupported(let line, let construct):
                "line \(line): unsupported YAML construct — \(construct)"
            }
        }
    }
#endif
