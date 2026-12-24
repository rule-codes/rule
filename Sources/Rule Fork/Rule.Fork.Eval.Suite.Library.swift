#if Command
    internal import Rule

    extension Rule.Fork.Eval.Suite {
        package enum Library: Swift.String, Swift.Sendable, Swift.Hashable {
            case testing = "swift-testing"
            case xctest
        }
    }
#endif
