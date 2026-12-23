#if Command
    internal import Rule

    extension Rule.Index {
        package enum Error: Swift.Error, Hashable, Sendable {
            case signature
            case compressed
            case version(Swift.UInt64)
            case malformed
        }
    }
#endif
