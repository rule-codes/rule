#if Command
    import Rule

    extension Rule.Compare.Declaration {
        package enum Kind: Sendable, Hashable {
            case function
            case initializer
            case property
        }
    }
#endif
