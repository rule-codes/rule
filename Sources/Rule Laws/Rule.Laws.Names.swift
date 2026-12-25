#if Command
    internal import Rule
    internal import Rule_Counted

    extension Rule.Laws {
        struct Names {
            let types: Rule.Counted.Types
            var protocols: [[Swift.String]: Subject] = [:]
            var hidden: Swift.Set<[Swift.String]> = []
            var aliases: [[Swift.String]: [Reference]] = [:]
            var bounds: [[Swift.String]: [Reference]] = [:]
        }
    }

    extension Rule.Laws.Names {
        init(_ files: [Rule.Laws.Visitor], types: Rule.Counted.Types) {
            self.init(types: types)
            for file in files {
                for alias in file.aliases { aliases[alias.path, default: []] += alias.targets }
                for bound in file.bounds { bounds[canonical(bound.path), default: []] += bound.references }
                for declared in file.protocols {
                    let path = canonical(declared.path)
                    protocols[path] = .init(name: path.joined(separator: "."), file: file.file, line: declared.line)
                    if !declared.isOpen { hidden.insert(path) }
                }
            }
            for (path, name) in shown(files.flatMap(\.aliases)) {
                guard let subject = protocols[path] else { continue }
                protocols[path] = .init(name: name, file: subject.file, line: subject.line)
            }
        }

        var subjects: [Rule.Laws.Subject] {
            protocols.filter { !hidden.contains($0.key) && !$0.value.name.split(separator: ".").contains { $0.hasPrefix("_") } }.map(\.value)
        }

        func shown(_ aliases: [Rule.Laws.Visitor.Alias]) -> [[Swift.String]: Swift.String] {
            var names: [[Swift.String]: Swift.String] = [:]
            for alias in aliases.sorted(by: { ($0.path.count, $0.path.joined(separator: ".")) < ($1.path.count, $1.path.joined(separator: ".")) }) {
                guard alias.isPublic, !alias.path.contains(where: { $0.hasPrefix("_") }), alias.targets.first?.path.last?.hasPrefix("_") == true,
                    let found = alias.targets.first.flatMap(known), protocols[found] != nil, names[found] == nil
                else { continue }
                names[found] = alias.path.joined(separator: ".")
            }
            return names
        }

        func canonical(_ path: [Swift.String]) -> [Swift.String] {
            types.canonical(path.joined(separator: ".")).split(separator: ".").map(Swift.String.init)
        }

        func known(_ reference: Rule.Laws.Reference) -> [Swift.String]? {
            for depth in (0...reference.scope.count).reversed() {
                let written = Swift.Array(reference.scope.prefix(depth)) + reference.path
                for path in [written, canonical(written)] where protocols[path] != nil || aliases[path] != nil || bounds[path] != nil { return path }
            }
            return nil
        }

        func protocols(of found: Rule.Laws.Visitor.Found) -> Swift.Set<Swift.String> {
            var names: Swift.Set<Swift.String> = []
            var seen: Swift.Set<[Swift.String]> = []
            var waiting = found.references
            for length in 0...found.owner.count { waiting += bounds[canonical(Swift.Array(found.owner.prefix(length)))] ?? [] }
            while let next = waiting.popLast() {
                guard let path = known(next), seen.insert(path).inserted else { continue }
                if let subject = protocols[path] { names.insert(subject.name) }
                waiting += aliases[path] ?? []
                waiting += bounds[path] ?? []
            }
            return names
        }
    }
#endif
