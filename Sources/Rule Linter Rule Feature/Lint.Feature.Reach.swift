#if Command
    internal import Lint

    extension Lint.Feature {
        package enum Reach: Sendable {
            case feature
            case app
        }
    }
#endif
