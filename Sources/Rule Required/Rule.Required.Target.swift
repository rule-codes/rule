#if Command
    internal import Product_Macro
    internal import Rule

    extension Rule.Required {
        @Memberwise
        package struct Target: Hashable, Sendable {
            package let name: Swift.String
            package let directory: Swift.String
        }
    }

    extension Rule.Required.Target {
        package func place(of file: Swift.String, suffix: Swift.String = " Tests") -> Swift.String? {
            guard file.hasPrefix(directory + "/"), file.hasSuffix(".swift") else { return nil }
            let stem = file.dropFirst(directory.count + 1).dropLast(6)
            return "Tests/\(name)\(suffix)/\(stem) Tests.swift"
        }
    }
#endif
