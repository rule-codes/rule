#if Command
    internal import Rule
    import Tagged
    import struct Swift.String

    extension Rule.CI.Validation.Corpus {
        package enum Expectation: String, Sendable, CaseIterable {
            case clean = "pass"
            case violating = "fail"
            case exempt = "edge"
        }
    }

    extension Rule.CI.Validation.Corpus.Expectation {
        var directory: String { rawValue }
    }

    extension Rule.CI.Validation.Corpus.Expectation {
        var expectsFindings: Bool { self == .violating }
    }
#endif
