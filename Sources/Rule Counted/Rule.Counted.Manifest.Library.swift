#if Command
    package import Git
    internal import Rule

    extension Rule.Counted.Manifest {
        package struct Library: Sendable, Hashable {
            package let product: Swift.String
            package let target: Swift.String
            package let path: Git.Path
            package let settings: [Swift.String]

            package init(product: Swift.String, target: Swift.String, path: Git.Path, settings: [Swift.String] = []) {
                self.product = product
                self.target = target
                self.path = path
                self.settings = settings
            }
        }
    }
#endif
