#if Command
    package import Rule

    extension Rule.Fork.Closure {
        package enum Use: Swift.Sendable, Swift.Hashable {
            case noticed(in: Upstream, sign: Swift.String)
            case bringing(Upstream, in: Upstream, sign: Swift.String)
            case brought(by: Upstream, in: Upstream)
            case tested(by: Upstream, bringing: Upstream)
            case inner(to: Upstream)
            case tests(of: Upstream)
        }
    }

    extension Rule.Fork.Closure.Use {
        var strength: Swift.Int {
            switch self {
            case .bringing: 5
            case .noticed: 4
            case .brought: 3
            case .tested: 2
            case .inner: 1
            case .tests: 0
            }
        }

        package var words: Swift.String {
            switch self {
            case .noticed(let user, let sign): "\(user.repository) \(sign)"
            case .bringing(let brought, let user, let sign): "\(user.repository) \(sign), and it brings in \(brought.repository), which is taken as a fork"
            case .brought(let by, let user): "\(user.repository) uses it beside the original of \(by.repository)"
            case .tested(let user, let brought): "only the tests of \(user.repository) use it, and it brings in \(brought.repository)"
            case .inner(let user): "only the own code of \(user.repository) uses it"
            case .tests(let user): "only the tests of \(user.repository) use it"
            }
        }
    }
#endif
