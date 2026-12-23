#if Command
    import Environment
    import File_System
    import Rule
    import Rule_Composition

    extension Rule.Application.Sweep {
        static func output(_ lines: [Swift.String]) throws(Rule::Rule.Error) {
            let text = lines.map { $0 + "\n" }.joined()
            guard let file = Environment.read("GITHUB_OUTPUT"), !file.isEmpty else {
                print(text, terminator: "")
                return
            }
            let path = try Rule.Application.Compose.path(file)
            let earlier = File.System.Stat.exists(at: path) ? try Rule::Rule.Composition.text(at: path) : ""
            try Rule.Application.Compose.write(earlier + text, at: file)
            print(text, terminator: "")
        }
    }
#endif
