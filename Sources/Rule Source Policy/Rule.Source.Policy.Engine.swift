package import Rule
package import Source_Profile

extension Rule.Source.Policy {
    package struct Engine: Sendable {
        package let id: Rule::Rule.Source.Engine.ID
        package let platform: Platform
        // swift-linter:disable:next raw concept
        // REASON: the engine's version as the policy pins it, free text such as `main` beside `0.65.1`: Version.Semantic and Version.Tools refuse those.
        package let version: Swift.String
        package let revision: Swift.String
        package let toolchain: Swift.String
        package let schema: Swift.String
        package let executable: Asset
        package let manifest: Asset?
        package let inventory: Asset?
        package let checksums: Asset?

        package init(
            id: Rule::Rule.Source.Engine.ID,
            platform: Platform,
            // swift-linter:disable:next raw concept
            // REASON: the engine's version as the policy pins it, free text such as `main` beside `0.65.1`: Version.Semantic and Version.Tools refuse those.
            version: Swift.String,
            revision: Swift.String,
            toolchain: Swift.String,
            schema: Swift.String,
            executable: Asset,
            manifest: Asset?,
            inventory: Asset?,
            checksums: Asset?
        ) {
            precondition(!version.isEmpty)
            precondition(!revision.isEmpty)
            precondition(!toolchain.isEmpty)
            precondition(!schema.isEmpty)
            precondition((manifest == nil) == (inventory == nil))
            precondition((manifest == nil) == (checksums == nil))
            self.id = id
            self.platform = platform
            self.version = version
            self.revision = revision
            self.toolchain = toolchain
            self.schema = schema
            self.executable = executable
            self.manifest = manifest
            self.inventory = inventory
            self.checksums = checksums
        }
    }
}
