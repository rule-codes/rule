internal import GitHub
public import Rule
import Tagged
import struct Swift.String

extension Rule.CI.Validation.Corpus {
    public enum Expectation: String, Sendable, CaseIterable {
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
