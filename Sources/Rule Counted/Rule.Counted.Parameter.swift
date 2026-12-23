#if Command
    package import Rule

    extension Rule.Counted {
        package struct Parameter: Sendable, Hashable {
            package let label: Swift.String?
            package let type: Swift.String
            package let defaulted: Swift.Bool
            package let closure: Closure?
            package let isInout: Swift.Bool

            package init(label: Swift.String?, type: Swift.String, defaulted: Swift.Bool, closure: Closure? = nil, isInout: Swift.Bool = false) {
                self.label = label
                self.type = type
                self.defaulted = defaulted
                self.closure = closure
                self.isInout = isInout
            }
        }
    }
#endif
