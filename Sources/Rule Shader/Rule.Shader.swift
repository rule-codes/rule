#if Command
    package import Rule

    extension Rule {
        package enum Shader {}
    }

    extension Rule.Shader {
        package static let release: Swift.String = "6.4.2"
    }
#endif
