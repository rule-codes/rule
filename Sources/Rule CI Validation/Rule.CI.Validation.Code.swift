import GitHub
public import Rule

import struct Swift.String

extension Rule.CI.Validation {
    public struct Code: Sendable, Hashable, Comparable, RawRepresentable,
        ExpressibleByStringLiteral, CustomStringConvertible
    {
        public let rawValue: String

        public init(rawValue: String) { self.rawValue = rawValue }
        public init(_ rawValue: String) { self.rawValue = rawValue }
        public init(stringLiteral value: String) { self.rawValue = value }
    }
}

extension Rule.CI.Validation.Code {

    public var description: String { rawValue }

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}
