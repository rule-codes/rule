#if Command
    internal import Rule

    extension Rule.Trap.Index {
        static func closed(_ node: Rule.Trap.Node) -> Swift.Bool {
            ["private", "fileprivate"].contains(node.texts["access"] ?? "")
        }

        static func parameters(_ node: Rule.Trap.Node) -> [Swift.String] {
            (node["params"]?.all("params") ?? []).map(\.name)
        }

        mutating func release(_ trees: [Rule.Trap.Node]) {
            var filled: Swift.Set<Swift.String> = []
            var started: Swift.Set<Swift.String> = []
            func visit(_ node: Rule.Trap.Node) {
                switch node.kind {
                case "struct_decl", "class_decl", "enum_decl", "extension_decl":
                    members(node.all("members"), &started)

                case "constructor_decl":
                    guard let body = node["body"], !node.implicit else { break }
                    let given = Self.parameters(node)
                    for (usr, source) in Self.assignments(body) where source.reference.map({ given.contains($0.name) }) ?? false {
                        if !Self.closed(node) { handed.insert(usr) }
                    }
                    let kept = Self.kept(body, Self.parameters(node))
                    if ["public", "open"].contains(node.texts["access"] ?? "") { free.formUnion(kept) }
                    let work = body.all("elements").filter { !($0.kind == "return_stmt" && $0.implicit) }
                    if let usr = node.texts["usr"], !kept.isEmpty, kept.count == work.count, kept.count == Self.parameters(node).count {
                        wrapping.insert(usr)
                    }
                    filled.formUnion(Self.written(body))

                default:
                    break
                }
                for child in node.children where child.kind.hasSuffix("_decl") { visit(child) }
            }
            for tree in trees { visit(tree) }
            handed.formUnion(free)
            empty.formUnion(started.subtracting(filled))
        }

        private mutating func members(_ members: [Rule.Trap.Node], _ started: inout Swift.Set<Swift.String>) {
            var stored: [Swift.String: Swift.String] = [:]
            for (number, member) in members.enumerated() {
                if member.kind == "var_decl", member.texts["readImpl"] == "stored", let usr = member.texts["usr"] {
                    stored[member.name] = usr
                    let setter = member.all("accessors").first { $0.flags.contains("set") }
                    if member.texts["writeImpl"] == "stored", let setter, setter.texts["access"] == "public" { free.insert(usr) }
                }
                if member.kind == "pattern_binding_decl", number + 1 < members.count, let usr = members[number + 1].texts["usr"],
                    let entry = member["pattern_entries"], let initial = entry["processed_init"] ?? entry["original_init"], Self.vacant(initial)
                {
                    started.insert(usr)
                }
            }
            for member in members where member.kind == "constructor_decl" && member.implicit && !Self.closed(member) {
                let parameters = Self.parameters(member)
                handed.formUnion(parameters.compactMap { stored[$0] })
                if let usr = member.texts["usr"], !parameters.isEmpty { wrapping.insert(usr) }
            }
        }

        private static func vacant(_ node: Rule.Trap.Node) -> Swift.Bool {
            let bare = Rule.Trap.Reading.bare(node)
            switch bare.kind {
            case "array_expr", "dictionary_expr": return bare.all("elements").isEmpty
            case "string_literal_expr": return bare.texts["value"]?.isEmpty ?? false
            case "call_expr": return Rule.Trap.Reading.arguments(bare).isEmpty && Rule.Trap.Reading.sized(bare.type)
            default: return false
            }
        }

        private static func property(_ node: Rule.Trap.Node) -> Swift.String? {
            let bare = Rule.Trap.Reading.bare(node)
            guard bare.kind == "member_ref_expr", let base = bare["base"], Rule.Trap.Reading.isSelf(base) else { return nil }
            return bare.reference?.usr
        }

        private static func count(_ node: Rule.Trap.Node, _ matches: (Rule.Trap.Node) -> Swift.Bool) -> Swift.Int {
            node.children.reduce(matches(node) ? 1 : 0) { $0 + count($1, matches) }
        }

        private static func assignments(_ body: Rule.Trap.Node) -> [(usr: Swift.String, source: Rule.Trap.Node)] {
            body.all("elements").compactMap { element in
                guard element.kind == "assign_expr", let target = element["dest"], let usr = property(target), let source = element["src"]
                else { return nil }
                return (usr, Rule.Trap.Reading.bare(source))
            }
        }

        private static func kept(_ body: Rule.Trap.Node, _ parameters: [Swift.String]) -> [Swift.String] {
            assignments(body).compactMap { usr, source in
                guard source.kind == "declref_expr", let name = source.reference?.name, parameters.contains(name),
                    count(body, { $0.kind == "declref_expr" && $0.reference?.name == name }) == 1,
                    count(body, { $0.kind == "member_ref_expr" && $0.reference?.usr == usr }) == 1
                else { return nil }
                return usr
            }
        }

        private static func written(_ body: Rule.Trap.Node) -> Swift.Set<Swift.String> {
            var written: Swift.Set<Swift.String> = []
            _ = count(body) { node in
                if let usr = property(node) { written.insert(usr) }
                return false
            }
            return written
        }
    }
#endif
