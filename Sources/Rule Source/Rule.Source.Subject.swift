package import GitHub
import Source_Measurement

extension Rule::Rule.Source.Subject {
    package var repository: GitHub::GitHub.Repository.Slug? {
        GitHub::GitHub.Repository.Slug(identity.prefix { $0 != "@" })
    }
}
