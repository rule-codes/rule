#if Command
    extension Manifest.Foreign {
        package struct Exception: Swift::Sendable, Swift::Hashable {
            package let dependency: Swift::String

            package let issue: Swift::String

            package init(dependency: Swift::String, issue: Swift::String) {
                self.dependency = dependency.lowercased()
                self.issue = issue
            }
        }
    }
#endif
