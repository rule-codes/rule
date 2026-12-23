#if Command
    package import Rule

    extension Rule.Trap {
        package struct Module {
            package let name: Swift.String
            package let own: Swift.Bool
            package let files: [(path: Swift.String, tree: Node, text: Swift.String)]

            package init(name: Swift.String, own: Swift.Bool, files: [(path: Swift.String, tree: Node, text: Swift.String)]) {
                self.name = name
                self.own = own
                self.files = files
            }
        }
    }
#endif
