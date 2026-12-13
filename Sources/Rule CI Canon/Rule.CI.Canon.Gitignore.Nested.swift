internal import Rule

extension Rule.CI.Canon.Gitignore {
    package enum Nested {
    }
}

extension Rule.CI.Canon.Gitignore.Nested {
    package static let text = """
        .build/
        .swiftpm/
        .benchmarks/

        """

    package static let roots = ["Tests", "Benchmarks"]

    package static let leaves = ["-app", "-server", "-film", "-cli"]

    // swift-linter:disable:next raw concept
    // REASON: a root folder's name as the directory listing gives it, compared by suffix only, never opened.
    package static func isLeaf(_ name: String) -> Bool {
        leaves.contains { name.hasSuffix($0) && name.count > $0.count }
    }

    package static func policies(declarations: [String]) -> [String: String] {
        Dictionary(
            uniqueKeysWithValues: roots.compactMap { root in
                declarations.contains("\(root)/Package.swift")
                    ? ("\(root)/.gitignore", text) : nil
            }
        )
    }
}
