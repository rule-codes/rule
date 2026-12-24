#if Command
    internal import Rule

    extension Rule.Counted {
        package struct Requirement: Sendable, Hashable {
            package let subject: Swift.String
            package let protocols: [Swift.String]
            package let same: Swift.String?

            package init(subject: Swift.String, protocols: [Swift.String] = [], same: Swift.String? = nil) {
                self.subject = subject
                self.protocols = protocols
                self.same = same
            }
        }
    }

    extension Rule.Counted.Requirement {

        static let unstated = "2"
    }
#endif
