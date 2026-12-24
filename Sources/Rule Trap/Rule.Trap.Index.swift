#if Command
    package import Rule

    extension Rule.Trap {
        package struct Index {
            var declarations: [Swift.String: Declaration] = [:]
            var named: [Swift.String: Swift.Set<Swift.String>] = [:]
            var overridden: Swift.Set<Swift.String> = []
            var counters: Swift.Set<Swift.String> = []
            var free: Swift.Set<Swift.String> = []
            var empty: Swift.Set<Swift.String> = []
            var handed: Swift.Set<Swift.String> = []
            var wrapping: Swift.Set<Swift.String> = []

            package init() {}
        }
    }

    extension Rule.Trap.Index {
        func witnesses(_ name: Swift.String, on type: Swift.String) -> [Swift.String] {
            guard type.hasPrefix("$s") else { return [] }
            var mangled = type.dropFirst(2)
            while let last = mangled.last, last == "D" || last == "z" || last == "m" { mangled = mangled.dropLast() }
            if mangled == "x" || mangled.hasPrefix("q") || mangled.hasSuffix("_p") || mangled.contains("Qz") || mangled.contains("Qy") { return [] }
            for marker in ["Vy", "Oy", "Cy"] {
                if let bound = mangled.firstRange(of: marker) { mangled = mangled[..<mangled.index(after: bound.lowerBound)] }
            }
            let prefix = "s:\(mangled)"
            return (named[name] ?? []).filter { $0.hasPrefix(prefix) }.sorted()
        }

        private struct Scope {
            var protocolMembers = false
            var hiddenProtocol = false
            var overridableClass = false
            var openClass = false
        }

        package mutating func add(_ tree: Rule.Trap.Node, module: Swift.String, own: Swift.Bool) {
            add(tree.all("items"), module: module, own: own, in: .init())
        }

        private mutating func add(_ nodes: [Rule.Trap.Node], module: Swift.String, own: Swift.Bool, in scope: Scope) {
            for node in nodes {
                switch node.kind {
                case "struct_decl", "enum_decl", "extension_decl":
                    add(node.all("members"), module: module, own: own, in: .init())

                case "class_decl":
                    var inner = Scope()
                    inner.overridableClass = !node.flags.contains("final")
                    inner.openClass = node.texts["access"] == "open"
                    add(node.all("members"), module: module, own: own, in: inner)

                case "protocol":
                    add(node.all("members"), module: module, own: own, in: .init(protocolMembers: true, hiddenProtocol: !Self.visible(node)))

                case "func_decl", "constructor_decl", "var_decl", "subscript_decl", "accessor_decl", "enum_element_decl":
                    record(node, module: module, own: own, in: scope)
                    if node.kind == "var_decl" || node.kind == "subscript_decl" {
                        for accessor in node.all("accessors") {
                            record(accessor, module: module, own: own, in: scope)
                        }
                    }

                default:
                    continue
                }
            }
        }

        private static func visible(_ node: Rule.Trap.Node) -> Swift.Bool {
            ["public", "package", "open"].contains(node.texts["access"] ?? "")
        }

        private mutating func record(_ node: Rule.Trap.Node, module: Swift.String, own: Swift.Bool, in scope: Scope) {
            guard let usr = node.texts["usr"] else { return }
            var declaration = Rule.Trap.Declaration(usr: usr, name: node.name, module: module, own: own)
            declaration.requirement = scope.protocolMembers
            declaration.hiddenProtocol = scope.hiddenProtocol
            declaration.opened = scope.openClass && node.texts["access"] == "open"
            declaration.parameters = Self.parameters(node)
            let final = node.flags.contains("final") || node.texts["access"] == "private" || node.kind == "constructor_decl"
            declaration.overridable = scope.overridableClass && !final && (scope.openClass || node.texts["access"] == "open")
            if scope.overridableClass, !final, overridden.contains(node.name) { declaration.overridable = true }
            declaration.unowned = node.all("attrs").contains { $0.kind == "reference_ownership_attr" && $0.flags.contains("unowned") }
            declarations[usr] = declaration
            if !scope.protocolMembers, node.kind != "accessor_decl" { named[node.name, default: []].insert(usr) }
            if node.all("attrs").contains(where: { $0.kind == "override_attr" }) { overridden.insert(node.name) }
        }
    }
#endif
