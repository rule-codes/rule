#if Command
    package import Git
    package import Rule

    extension Rule.Fork.Follow {
        package struct Deletion: Swift.Sendable, Swift.Hashable {
            package var path: Git.Path
            package var standing: Standing

            package init(path: Git.Path, standing: Standing) {
                self.path = path
                self.standing = standing
            }
        }
    }
#endif
