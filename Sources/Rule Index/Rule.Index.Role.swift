package import Rule

extension Rule.Index {
    package struct Role: OptionSet, Hashable, Sendable {
        package let rawValue: Swift.UInt64

        package init(rawValue: Swift.UInt64) {
            self.rawValue = rawValue
        }
    }
}

extension Rule.Index.Role {
    package static let definition = Self(rawValue: 1 << 1)
    package static let reference = Self(rawValue: 1 << 2)
    package static let write = Self(rawValue: 1 << 4)
    package static let implicit = Self(rawValue: 1 << 8)
    package static let child = Self(rawValue: 1 << 9)
    package static let base = Self(rawValue: 1 << 10)
    package static let override = Self(rawValue: 1 << 11)
}
