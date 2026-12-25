#if Command
    internal import Rule

    extension Rule.Reason {
        package struct Digest: Sendable, Hashable {
            package let rawValue: Swift.String

            package init(_ text: Swift.String) {
                self.rawValue = text
            }
        }
    }

    extension Rule.Reason.Digest: Swift.ExpressibleByStringLiteral {
        package init(stringLiteral value: Swift.String) {
            self.init(value)
        }
    }

    extension Rule.Reason.Digest: Swift.CustomStringConvertible {
        package var description: Swift.String { rawValue }
    }
#endif
