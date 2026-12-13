internal import Rule

extension Rule.Readme {
    package enum Match: Sendable, Hashable {
        case strict
        case loose
    }
}
