#if Command
    package import Rule
    package import Source_Profile
    package import Version

    extension Rule.Source.Policy {
        package struct Engine: Sendable {
            package let id: Rule::Rule.Source.Engine.ID
            package let platform: Platform
            package let version: Pin
            package let revision: Version.Opaque
            package let toolchain: Swift.String
            package let schema: Swift.String
            package let executable: Asset
            package let manifest: Asset?
            package let inventory: Asset?
            package let checksums: Asset?

            package init(
                id: Rule::Rule.Source.Engine.ID,
                platform: Platform,
                version: Pin,
                revision: Version.Opaque,
                toolchain: Swift.String,
                schema: Swift.String,
                executable: Asset,
                manifest: Asset?,
                inventory: Asset?,
                checksums: Asset?
            ) {
                precondition(!revision.value.isEmpty)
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
#endif
