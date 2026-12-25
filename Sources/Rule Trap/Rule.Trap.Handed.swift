#if Command
    internal import Rule

    extension Rule.Trap {
        struct Handed: Hashable {
            var entry = Entry()
            var types: [Swift.String: Swift.String] = [:]
            var left: Swift.Set<Swift.String> = []
            var receiver: Swift.String?
        }
    }

    extension Rule.Trap.Handed {
        static func unmarked(_ type: Swift.String) -> Swift.String {
            var name = type.hasPrefix("$s") ? type.dropFirst(2) : type[...]
            while let last = name.last, last == "D" || last == "z" { name = name.dropLast() }
            return Swift.String(name)
        }

        func written(in tree: Rule.Trap.Node) -> Rule.Trap.Node {
            guard !types.isEmpty else { return tree }
            return tree.replacing { type in
                let name = Self.unmarked(type)
                let end = type.hasSuffix("zD") ? "zD" : "D"
                if let known = types[name] { return "$s\(known)\(end)" }
                for mark in ["Sg", "m"] where name.hasSuffix(mark) {
                    if let known = types[Swift.String(name.dropLast(mark.count))] { return "$s\(known)\(mark)\(end)" }
                }
                return nil
            }
        }
    }
#endif
