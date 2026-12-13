package import GitHub
package import Rule

extension Rule.CI.Canon.Gitignore {
    package enum Class: String, CaseIterable, Sendable, Equatable {
        case package

        case scaffold

        case rule

        case product

        case generator
    }
}

extension Rule.CI.Canon.Gitignore.Class {
    // swift-linter:disable:next raw concept
    // REASON: a path inside the control-plane checkout, interpolated from the class name; its one caller parses it with File.Path and treats failure as no canon; looked at File.Path.
    internal var canonPath: String { "canon/gitignore-\(rawValue).txt" }

    package static let assignments: [GitHub::GitHub.Repository.Slug: Self] = [:]

    package static func of(repository: GitHub::GitHub.Repository.Slug, manifest: String?) -> Rule.CI.Canon.Gitignore.Class {
        if let assigned = assignments[repository] { return assigned }
        if ["rule-codes/.github", "rule-codes/rule"].contains(repository.description) { return .rule }
        guard let manifest else { return .scaffold }
        if manifest.contains("Generation\"") || manifest.contains("Generator\"") {
            return .generator
        }
        return .package
    }
}
