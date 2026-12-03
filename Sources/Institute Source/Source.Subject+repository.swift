package import GitHub
import Source_Measurement

extension Source_Measurement::Source.Subject {
    /// The `owner/name` before the `@` of a CI subject's identity; any other identity names no repository.
    package var repository: GitHub::GitHub.Repository.Slug? {
        GitHub::GitHub.Repository.Slug(identity.prefix { $0 != "@" })
    }
}
