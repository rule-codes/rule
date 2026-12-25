#if Command
    internal import File_System
    internal import Rule
    import Tagged
    import struct Swift.String

    extension Rule.CI.Validation.Corpus {
        package enum Expectation: Swift.String, Sendable, CaseIterable {
            case clean = "pass"
            case violating = "fail"
            case exempt = "edge"
        }
    }

    extension Rule.CI.Validation.Corpus.Expectation {
        var directory: File.Path.Component { File.Path.Component(unchecked: rawValue) }
    }

    extension Rule.CI.Validation.Corpus.Expectation {
        var expectsFindings: Bool { self == .violating }
    }
#endif
