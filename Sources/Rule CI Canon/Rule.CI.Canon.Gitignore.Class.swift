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
    }
}

extension Rule.CI.Canon.Gitignore.Class {
    internal var canonPath: Git.Path { "canon/gitignore-\(rawValue).txt" }

    package static let assignments: [Rule::Rule.Repository.Slug: Self] = [:]

    package static func of(repository: Rule::Rule.Repository.Slug, manifest: String?) -> Rule.CI.Canon.Gitignore.Class {
        if let assigned = assignments[repository] { return assigned }
        if ["rule-codes/.github", "rule-codes/rule"].contains(repository.description) { return .rule }
        if repository.owner.description == "rule-forks" { return .fork }
        guard let manifest else { return .scaffold }
        if manifest.contains("Generation\"") || manifest.contains("Generator\"") {
            return .generator
        }
        return .package
    }
}
