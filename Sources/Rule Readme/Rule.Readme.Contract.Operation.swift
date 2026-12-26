#if Command
    package import Rule

    extension Rule.Readme.Contract {
        package struct Operation: Sendable, Hashable {
            package let name: Swift.String
            package let method: Swift.String?
            package let path: Rule.Readme.Contract.Template?
            package let isUnread: Swift.Bool

            package init(name: Swift.String, method: Swift.String? = nil, path: Rule.Readme.Contract.Template? = nil, isUnread: Swift.Bool = false) {
                self.name = name
                self.method = method
                self.path = path
                self.isUnread = isUnread
            }
        }
    }
#endif
