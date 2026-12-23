#if Command
    internal import Lint
    internal import Lint_Place

    extension Lint.Feature {
        package enum Reach: Sendable {
            case feature
            case app
        }
    }
#endif
