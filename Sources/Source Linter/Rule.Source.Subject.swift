extension Rule.Source.Subject {
    /// The Swift paths of the subject that swift-linter reads, in the
    /// subject's order.
    ///
    /// swift-linter walks the package root itself and leaves out two kinds
    /// of file that Git lists: a file under a `.docc` directory or a tool
    /// directory (`.build`, `.swiftpm`, `.benchmarks`, `DerivedData`,
    /// `Carthage`, `Pods`), and a file that says in its leading comments
    /// that a program writes it (`// swift-format-ignore-file`). A file it
    /// leaves out has no observation, so the linter is not held to it; the
    /// other engines still measure it.
    ///
    /// - Parameter generated: the paths, as the subject lists them, of the
    ///   files that say they are generated (see ``isGenerated(_:)``).
    public func linted(generated: Swift.Set<Swift.String>) -> [Swift.String] {
        paths(of: .swift).filter { path in
            !generated.contains(path) && !Self.isWalkerExcluded(path)
        }
    }

    private static let walkerExcludedDirectories: Swift.Set<Swift.Substring> = [
        ".build", ".swiftpm", ".benchmarks", "DerivedData", "Carthage", "Pods",
    ]

    private static func isWalkerExcluded(_ path: Swift.String) -> Swift.Bool {
        path.split(separator: "/").dropLast().contains { component in
            walkerExcludedDirectories.contains(component) || component.hasSuffix(".docc")
        }
    }

    /// Whether a Swift file says, in the comments before its first token,
    /// that a program writes it: a line comment that is exactly
    /// `// swift-format-ignore-file`. swift-format leaves such a file alone
    /// and so does swift-linter.
    public static func isGenerated(_ bytes: [Swift.UInt8]) -> Swift.Bool {
        let directive = Swift.Array("// swift-format-ignore-file".utf8)
        let slash = Swift.UInt8(ascii: "/")
        let star = Swift.UInt8(ascii: "*")
        let newline = Swift.UInt8(ascii: "\n")
        let carriageReturn = Swift.UInt8(ascii: "\r")
        var index = 0
        if bytes.starts(with: [0xEF, 0xBB, 0xBF]) { index = 3 }
        if bytes[index...].starts(with: Swift.Array("#!".utf8)) {
            while index < bytes.count, bytes[index] != newline { index += 1 }
        }
        while index < bytes.count {
            let byte = bytes[index]
            switch byte {
            case Swift.UInt8(ascii: " "), Swift.UInt8(ascii: "\t"), newline, carriageReturn, 0x0B, 0x0C:
                index += 1

            case slash where index + 1 < bytes.count && bytes[index + 1] == slash:
                let start = index
                while index < bytes.count, bytes[index] != newline, bytes[index] != carriageReturn {
                    index += 1
                }
                if bytes[start..<index].elementsEqual(directive) { return true }

            case slash where index + 1 < bytes.count && bytes[index + 1] == star:
                index += 2
                var depth = 1
                while index < bytes.count, depth > 0 {
                    if bytes[index] == slash, index + 1 < bytes.count, bytes[index + 1] == star {
                        depth += 1
                        index += 2
                    } else if bytes[index] == star, index + 1 < bytes.count, bytes[index + 1] == slash {
                        depth -= 1
                        index += 2
                    } else {
                        index += 1
                    }
                }

            default:
                return false
            }
        }
        return false
    }
}
