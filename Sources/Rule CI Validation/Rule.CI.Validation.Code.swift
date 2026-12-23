#if Command
    package import Rule

    import struct Swift.String

    extension Rule.CI.Validation {
        package struct Code: Sendable, Hashable, Comparable, RawRepresentable,
            ExpressibleByStringLiteral, CustomStringConvertible
        {
            package let rawValue: String

            package init(rawValue: String) { self.rawValue = rawValue }
            package init(_ rawValue: String) { self.rawValue = rawValue }
            package init(stringLiteral value: String) { self.rawValue = value }
        }
    }

    extension Rule.CI.Validation.Code {

        package var description: String { rawValue }

        package static func < (lhs: Rule.CI.Validation.Code, rhs: Rule.CI.Validation.Code) -> Bool { lhs.rawValue < rhs.rawValue }
    }
#endif
