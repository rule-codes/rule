#if Command
    internal import Rule

    extension Rule.Waiver {
        package enum Kind: Swift.String, Sendable, CaseIterable {
            case unchecked = "unchecked Sendable"
            case unsafe = "nonisolated(unsafe)"
            case preconcurrency
            case assumption = "assumeIsolated"
            case cast = "unsafeBitCast"
            case attribute = "unsafe attribute"
            case mode = "language mode"
            case flag = "compiler flag"
            case template = "macro template"
        }
    }
#endif
