public import Rule

extension Rule.CI.Canon.Gitignore {
    public enum Nested {
    }
}

extension Rule.CI.Canon.Gitignore.Nested {
    public static let text = """
        .build/
        .swiftpm/
        .benchmarks/

        """

    public static let roots = ["Tests", "Benchmarks"]

    public static let leaves = ["-app", "-server", "-film", "-cli"]

    // swift-linter:disable:next raw concept
    // REASON: a root folder's name as the directory listing gives it, compared by suffix only, never opened.
    public static func isLeaf(_ name: String) -> Bool {
        leaves.contains { name.hasSuffix($0) && name.count > $0.count }
    }

    public static func policies(declarations: [String]) -> [String: String] {
        Dictionary(
            uniqueKeysWithValues: roots.compactMap { root in
                declarations.contains("\(root)/Package.swift")
                    ? ("\(root)/.gitignore", text) : nil
            }
        )
    }
}
