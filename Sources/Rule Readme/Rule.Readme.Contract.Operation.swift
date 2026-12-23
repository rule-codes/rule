#if Command
    internal import Rule

    extension Rule.Readme.Contract {
        package struct Operation: Sendable, Hashable {
            package let name: Swift.String
            package let method: Swift.String?
            package let path: Swift.String?

            package init(name: Swift.String, method: Swift.String? = nil, path: Swift.String? = nil) {
                self.name = name
                self.method = method
                self.path = path
            }
        }
    }
#endif
