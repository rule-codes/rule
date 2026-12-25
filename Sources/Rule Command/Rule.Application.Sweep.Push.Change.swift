#if Command
    import Rule

    extension Rule.Application.Sweep.Push {
        enum Change: Sendable {
            case patch(Swift.String)
            case readme(Swift.String)
        }
    }

    extension Rule.Application.Sweep.Push.Change {
        var file: Swift.String {
            switch self {
            case .patch(let file), .readme(let file): file
            }
        }
    }
#endif
