extension Rule.Source.Profile.Engine {
    package struct Configuration: Equatable, Sendable {
        package let digest: Rule::Rule.Source.Profile.Digest
        // swift-linter:disable:next raw concept
        // REASON: a field of the serialized source profile, written into its JSON and handed to the engine as an argument; the profile's digest covers the text as written; looked at File.Path.
        package let path: Swift.String

        package init(
            digest: Rule::Rule.Source.Profile.Digest,
            // swift-linter:disable:next raw concept
            // REASON: a field of the serialized source profile, written into its JSON and handed to the engine as an argument; the profile's digest covers the text as written; looked at File.Path.
            path: Swift.String
        ) {
            self.digest = digest
            self.path = path
        }
    }
}
