#if Command
    package import Rule
    import Source_Measurement

    extension Rule::Rule.Source.Subject {
        package var repository: Rule::Rule.Repository.Slug? {
            Rule::Rule.Repository.Slug(identity.prefix { $0 != "@" })
        }
    }
#endif
