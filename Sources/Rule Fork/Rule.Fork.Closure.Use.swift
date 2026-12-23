#if Command
    package import Rule

    extension Rule.Fork.Closure {
        package enum Use: Swift.Sendable, Swift.Hashable {
            case noticed(in: Upstream, sign: Swift.String)
            case tested(by: Upstream, bringing: Upstream)
            case inner(to: Upstream)
            case tests(of: Upstream)
        }
    }

    extension Rule.Fork.Closure.Use {
        var strength: Swift.Int {
            switch self {
            case .noticed: 3
            case .tested: 2
            case .inner: 1
            case .tests: 0
            }
        }

        package var words: Swift.String {
            switch self {
            case .noticed(let user, let sign): "\(user.repository) \(sign)"
            case .tested(let user, let brought): "only the tests of \(user.repository) use it, and it brings in \(brought.repository)"
            case .inner(let user): "only the own code of \(user.repository) uses it"
            case .tests(let user): "only the tests of \(user.repository) use it"
            }
        }
    }
#endif
