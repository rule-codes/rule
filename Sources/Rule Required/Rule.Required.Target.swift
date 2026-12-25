#if Command
    package import Git
    internal import Product_Macro
    internal import Rule

    extension Rule.Required {
        @Memberwise
        package struct Target: Hashable, Sendable {
            package let name: Swift.String
            package let directory: Git::Git.Path
        }
    }

    extension Rule.Required.Target {
        package func place(of file: Git::Git.Path, suffix: Swift.String = " Tests") -> Swift.String? {
            let file = file.description
            let directory = directory.description
            guard file.hasPrefix(directory + "/"), file.hasSuffix(".swift") else { return nil }
            let stem = file.dropFirst(directory.count + 1).dropLast(6)
            return "Tests/\(name)\(suffix)/\(stem) Tests.swift"
        }
    }
#endif
