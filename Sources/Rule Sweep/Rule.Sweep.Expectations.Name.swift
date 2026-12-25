#if Command
    import Git
    import Rule

    extension Rule.Sweep.Expectations {
        enum Name {}
    }

    extension Rule.Sweep.Expectations.Name {
        static func reference(_ path: Git::Git.Path) -> Swift.String {
            let last = path.components.last.map(Swift.String.init) ?? path.description
            return Swift.String(last.prefix { $0 != "." })
        }

        static func candidates(file: Git::Git.Path, test: Swift.String) -> [Swift.String] {
            let last = file.components.last.map(Swift.String.init) ?? file.description
            var names = [last]
            if let dot = last.lastIndex(of: "."), dot != last.startIndex { names.append(Swift.String(last[..<dot])) }
            if !test.isEmpty { names.append(test) }
            return names
        }
    }
#endif
