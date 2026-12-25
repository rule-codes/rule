#if Command
    package import Rule

    extension Rule.Fork.Eval {
        package struct Suite: Swift.Sendable, Swift.Hashable {
            package var name: Swift.String
            package var library: Library

            package init(name: Swift.String, library: Library) {
                self.name = name
                self.library = library
            }
        }
    }

    extension Rule.Fork.Eval.Suite {
        package var module: Swift.String { Swift.String(name.prefix { $0 != "." }) }

        package var floor: Swift.String { "\(module) \(library.rawValue)" }

        package var pattern: Swift.String {
            if name == module { return "^\(name)\\.[^/]+\\(" }
            let escaped = name.map { $0.isLetter || $0.isNumber || $0 == "_" ? Swift.String($0) : "\\\($0)" }.joined()
            return "^\(escaped)/"
        }

        package static func all(listed output: Swift.String) -> [Self] {
            var seen: Swift.Set<Self> = []
            return output.split(separator: "\n").compactMap { line -> Self? in
                guard let dot = line.firstIndex(of: "."), dot != line.startIndex, !line[..<dot].contains(" ") else { return nil }
                let library: Library = line.hasSuffix(")") ? .testing : .xctest
                let slash = line.firstIndex(of: "/")
                if library == .xctest, slash == nil || line.contains(" ") { return nil }
                let suite = Self(name: Swift.String(line[..<(slash ?? dot)]), library: library)
                return seen.insert(suite).inserted ? suite : nil
            }
        }
    }
#endif
