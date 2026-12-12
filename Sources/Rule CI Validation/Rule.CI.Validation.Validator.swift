import GitHub
public import Rule

import struct Swift.String

extension Rule.CI.Validation {
    public protocol Validator: Sendable {
        var rules: [Code] { get }

        func findings(in subject: Subject) throws(Defect) -> [Finding]
    }
}
