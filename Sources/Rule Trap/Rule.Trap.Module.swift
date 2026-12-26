#if Command
    package import Path
    package import Rule

    extension Rule.Trap {
        package struct Module {
            package let name: Swift.String
            package let package: Swift.String
            package let own: Swift.Bool
            package let files: [(path: Path::Path, tree: Node, text: Swift.String)]

            package init(name: Swift.String, package: Swift.String, own: Swift.Bool, files: [(path: Path::Path, tree: Node, text: Swift.String)]) {
                self.name = name
                self.package = package
                self.own = own
                self.files = files
            }
        }
    }
#endif
