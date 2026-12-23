#if Command
    import Rule

    extension Rule.Sweep.Expectations {
        enum Name {}
    }

    extension Rule.Sweep.Expectations.Name {
        static func reference(_ path: Swift.String) -> Swift.String {
            let last = path.split(separator: "/").last.map(Swift.String.init) ?? path
            return Swift.String(last.prefix { $0 != "." })
        }

        static func candidates(file: Swift.String, test: Swift.String) -> [Swift.String] {
            let last = file.split(separator: "/").last.map(Swift.String.init) ?? file
            var names = [last]
            if let dot = last.lastIndex(of: "."), dot != last.startIndex { names.append(Swift.String(last[..<dot])) }
            if !test.isEmpty { names.append(test) }
            return names
        }
    }
#endif
