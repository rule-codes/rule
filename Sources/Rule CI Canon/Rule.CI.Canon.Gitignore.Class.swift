#if Command
    internal import Git
    package import Rule

    extension Rule.CI.Canon.Gitignore {
        package enum Class: String, CaseIterable, Sendable, Equatable {
            case package

            case scaffold

            case rule

            case product

            case generator

            case fork

            case profile

            case legal

            case reproducers

            case tap

            case dotfiles

            case skills
        }
    }

    extension Rule.CI.Canon.Gitignore.Class {
        internal var canonPath: Git.Path { "canon/gitignore-\(rawValue).txt" }

        package static let assignments: [Rule::Rule.Repository.Slug: Self] = [
            .init(owner: "rule-law", name: "legal"): .legal,
            .init(owner: "rule-codes", name: "toolchain-issues"): .reproducers,
        ]

        package static func of(repository: Rule::Rule.Repository.Slug, manifest: String?) -> Rule.CI.Canon.Gitignore.Class {
            if let assigned = assignments[repository] { return assigned }
            if repository.description == "rule-codes/rule" { return .rule }
            if repository.owner.description == "rule-forks" { return .fork }
            if repository.description.hasSuffix("/.github") { return .profile }
            guard let manifest else { return conventional(repository) ?? .scaffold }
            if manifest.contains("Generation\"") || manifest.contains("Generator\"") {
                return .generator
            }
            return .package
        }

        private static func conventional(_ repository: Rule::Rule.Repository.Slug) -> Rule.CI.Canon.Gitignore.Class? {
            let name = repository.description
            if name.hasSuffix("/dotfiles") { return .dotfiles }
            if name.hasSuffix("/skills") || name.hasSuffix("/Skills") { return .skills }
            if name.contains("/homebrew-") { return .tap }
            return nil
        }
    }
#endif
