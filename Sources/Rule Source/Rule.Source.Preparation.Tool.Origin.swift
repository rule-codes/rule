#if Command
    internal import File_System
    internal import JSON
    internal import Rule
    internal import Source_Profile

    extension Rule.Source.Preparation.Tool {
        package enum Origin: Sendable, Equatable {
            case published(asset: Swift.String)
            case local
        }
    }
#endif
