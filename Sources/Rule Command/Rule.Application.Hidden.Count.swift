#if Command
    import Object_Code
    import Rule

    extension Rule.Application.Hidden {
        struct Count {
            var functions = 0
            var hidden = 0
            var unknown = 0
            var sources: [`Object Code`.Hidden.Source: Swift.Int] = [:]
        }
    }
#endif
