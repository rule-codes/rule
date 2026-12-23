#if Command
    package import Git
    internal import Rule
    package import Version

    extension Rule.Source.Policy.Engine {
        package enum Pin: Sendable, Equatable {
            case release(Version.Semantic)
            case branch(Git.Branch)
        }
    }

    extension Rule.Source.Policy.Engine.Pin: CustomStringConvertible {
        package var description: Swift.String {
            switch self {
            case .release(let version): version.description
            case .branch(let branch): branch.description
            }
        }
    }
#endif
