import Rule

extension Rule.Application.Allocations {
    struct Source: Sendable, Hashable {
        let package: Swift.String
        let traits: [Swift.String]
        let support: [Swift.String]
        // swift-linter:disable:next raw concept
        // REASON: an absolute folder that the scratch manifest writes into `.package(path:)` as text.
        let checkout: Swift.String?
    }
}
