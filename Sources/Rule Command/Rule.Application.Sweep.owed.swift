#if Command
    import File_System
    import Rule
    import Rule_Composition

    extension Rule.Application.Sweep {
        static func owed(_ file: Swift.String) throws(Rule::Rule.Error) -> Swift.Set<Swift.String> {
            let path = try Rule.Application.Compose.path(file)
            guard File.System.Stat.exists(at: path) else { return [] }
            return Swift.Set(try Rule::Rule.Composition.text(at: path).split(whereSeparator: \.isWhitespace).map(Swift.String.init))
        }
    }
#endif
