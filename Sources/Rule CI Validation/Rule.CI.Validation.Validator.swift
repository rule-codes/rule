#if Command
    package import Rule

    import struct Swift.String

    extension Rule.CI.Validation {
        package protocol Validator: Sendable {
            var rules: [Rule.CI.Validation.Code] { get }

            func findings(in subject: Subject) throws(Defect) -> [Finding]
        }
    }
#endif
