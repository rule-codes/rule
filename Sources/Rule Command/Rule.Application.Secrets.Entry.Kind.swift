#if Command
    import Object_Code
    import Rule

    extension Rule.Application.Secrets.Entry {
        enum Kind: Swift.String {
            case branch
            case address
            case time
            case unknown
            case trap
            case release
        }
    }
#endif
