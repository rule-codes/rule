#if Command
    import Path
    import Rule
    import Rule_Reason

    extension Rule.Trap.Listing {
        struct Gathering {
            var index = Rule.Trap.Index()
            var bodies: [Rule.Trap.Body] = []
            var owners: [Swift.String: [Swift.Int]] = [:]
            var broken: Swift.Set<Swift.String> = []
            var referred: Swift.Set<Swift.String> = []
            var imports: [Swift.String: Swift.Set<Swift.String>] = [:]
            var cleared: [Swift.Int: Swift.Set<Rule.Trap.Spot>] = [:]
            var pending: [Swift.Int: Swift.Set<Rule.Trap.Spot>] = [:]
        }
    }

    extension Rule.Trap.Listing.Gathering {
        mutating func gather(_ module: Rule.Trap.Module) {
            let trees = module.files.map(\.tree)
            imports[module.name, default: []].formUnion(
                trees.flatMap { $0.all("items") }.filter { $0.kind == "import_decl" }.compactMap { $0.texts["module_path"] }
            )
            index.count(trees)
            index.release(trees)
            for _ in 0..<2 {
                for tree in trees { index.add(tree, module: module.name, own: module.own) }
            }
            index.suppose(trees)
            index.close(trees)
            let before = (bodies: bodies.count, owners: owners)
            func again(_ gathering: inout Self) {
                gathering.bodies.removeLast(gathering.bodies.count - before.bodies)
                gathering.owners = before.owners
                gathering.broken = []
                for file in module.files { gathering.gather(file.tree.all("items"), file: file.path, module: module) }
            }
            again(&self)
            while index.drop(broken) { again(&self) }
            for _ in 0..<3 {
                let changed = learn(from: before.bodies)
                if !changed { break }
                again(&self)
            }
            let traps = trapping(passed: false)
            for number in bodies.indices.dropFirst(before.bodies) where !traps[number] { bodies[number].source = nil }
            index.caps = []
            index.entries = [:]
            index.closed = [:]
            referred = []
        }

        private mutating func learn(from first: Swift.Int) -> Swift.Bool {
            var changed = false
            var entries: [Swift.String: Rule.Trap.Entry] = [:]
            var barred = referred
            for body in bodies[first...] {
                for symbol in body.symbols {
                    let open = index.declarations[symbol]?.overridable ?? false
                    let summary = open ? Rule.Trap.Summary(parameters: body.summary.parameters, needs: body.summary.needs) : body.summary
                    guard index.summaries[symbol] != summary else { continue }
                    index.summaries[symbol] = summary
                    changed = true
                }
                for call in body.calls {
                    for usr in call.callees where index.closed[usr] != nil {
                        guard let entry = call.entry else {
                            barred.insert(usr)
                            continue
                        }
                        entries[usr] = entries[usr].map { $0.met(entry) } ?? entry
                    }
                }
            }
            for usr in barred { entries[usr] = nil }
            if entries != index.entries {
                index.entries = entries
                changed = true
            }
            return changed
        }
    }

    extension Rule.Trap.Listing.Gathering {
        mutating func gather(
            _ nodes: [Rule.Trap.Node],
            file: Path::Path,
            module: Rule.Trap.Module,
            aliases: [Swift.String] = [],
            given: [Swift.String] = [],
            settable: Swift.Bool = false,
            held: Swift.String = ""
        ) {
            for node in nodes {
                switch node.kind {
                case "struct_decl", "enum_decl", "extension_decl", "class_decl", "protocol":
                    gather(node.all("members"), file: file, module: module)

                case "var_decl", "subscript_decl":
                    gather(
                        node.all("accessors"),
                        file: file,
                        module: module,
                        aliases: node.texts["usr"].map { [$0] } ?? [],
                        given: Self.parameters(node),
                        settable: node.all("accessors").contains { $0.flags.contains("set") && Self.visible($0) },
                        held: node.name
                    )

                case "func_decl", "constructor_decl", "destructor_decl", "accessor_decl":
                    guard !node.implicit, let body = node["body"] else { continue }
                    read(body, of: node, file: file, module: module, symbols: (node.texts["usr"].map { [$0] } ?? []) + aliases, given: given, settable: settable, held: held)

                case "pattern_binding_decl":
                    guard !node.implicit else { continue }
                    read(node, of: node, file: file, module: module, symbols: [])

                case "top_level_code_decl":
                    guard let body = node["body"] else { continue }
                    read(body, of: node, file: file, module: module, symbols: [])

                default:
                    continue
                }
            }
        }

        private static func visible(_ node: Rule.Trap.Node) -> Swift.Bool {
            ["public", "open"].contains(node.texts["access"] ?? "")
        }

        private static func entered(_ node: Rule.Trap.Node, settable: Swift.Bool) -> Swift.Bool {
            switch node.kind {
            case "func_decl", "constructor_decl": visible(node)
            case "accessor_decl": node.flags.isDisjoint(with: ["willSet", "didSet"]) ? visible(node) : settable
            default: true
            }
        }

        private static func parameters(_ node: Rule.Trap.Node) -> [Swift.String] {
            (node["params"]?.all("params") ?? []).map(\.name)
        }

        private mutating func read(
            _ body: Rule.Trap.Node,
            of node: Rule.Trap.Node,
            file: Path::Path,
            module: Rule.Trap.Module,
            symbols: [Swift.String],
            given: [Swift.String] = [],
            settable: Swift.Bool = false,
            held: Swift.String = ""
        ) {
            var reading = Rule.Trap.Reading(index: index, parameters: .init(Self.parameters(node) + given))
            reading.making = node.kind == "constructor_decl"
            reading.hidden = node.kind == "destructor_decl" || Rule.Trap.Index.closed(node)
            reading.capturing = module.own
            reading.read(body, usr: symbols.first ?? "")
            broken.formUnion(reading.broken)
            referred.formUnion(reading.referred)
            let found = reading.found
            let calls = reading.calls
            var made = Rule.Trap.Body(
                usr: symbols.first ?? "",
                name: held.isEmpty ? node.name : held,
                file: file,
                package: module.package,
                module: module.name,
                own: module.own,
                expanded: node.expanded,
                visible: Self.entered(node, settable: settable),
                start: node.start ?? 0,
                end: node.end ?? 0
            )
            made.found = found
            made.calls = calls
            made.parameters = Self.parameters(node) + given
            let owner = reading.making ? nil : index.owner(of: made.usr)
            made.source = .init(
                tree: body,
                parameters: node["params"]?.all("params") ?? [],
                making: reading.making,
                hidden: reading.hidden,
                entry: index.entries[made.usr],
                state: .init(index.caps.filter { $0.owner == owner }.map(\.relation)),
                own: Rule.Trap.Source.own(body)
            )
            made.summary = .of(reading.outcomes, parameters: made.parameters, needs: Self.needs(reading))
            made.symbols = Self.symbols(node, symbols)
            for symbol in symbols { owners[symbol, default: []].append(bodies.count) }
            bodies.append(made)
        }

        private static func symbols(_ node: Rule.Trap.Node, _ symbols: [Swift.String]) -> [Swift.String] {
            guard node.kind == "accessor_decl" else { return symbols }
            return symbols.dropFirst().map { node.flags.contains("get") ? $0 : "set \($0)" }
        }

        private static func needs(_ reading: Rule.Trap.Reading) -> Swift.Set<Rule.Trap.Relation>? {
            var needs: Swift.Set<Rule.Trap.Relation> = []
            for asked in reading.found.filter({ $0.kind != .unseen || $0.filled }).map(\.needs) + reading.calls.map(\.needs) {
                guard let asked else { return nil }
                needs.formUnion(asked)
            }
            return needs.count > 16 ? nil : needs
        }

        func carrying(_ trapping: [Swift.Bool]) -> [Swift.Bool] {
            var carrying = bodies.map { body in
                body.found.contains(where: \.carried)
                    || body.calls.contains { call in call.vague && call.handed && call.callees.contains { (owners[$0] ?? []).contains { trapping[$0] } } }
            }
            var changed = true
            while changed {
                changed = false
                for (number, body) in bodies.enumerated() where !carrying[number] {
                    guard body.calls.contains(where: { call in call.handed && call.callees.contains { (owners[$0] ?? []).contains { carrying[$0] } } }) else { continue }
                    carrying[number] = true
                    changed = true
                }
            }
            return carrying
        }

        func trapping(passed: Swift.Bool, carrying: [Swift.Bool]? = nil, near: [Swift.String: Swift.Set<Swift.String>]? = nil) -> [Swift.Bool] {
            var trapping = bodies.map { body in body.found.contains { (carrying == nil || !$0.carried) && ($0.kind != .unseen || $0.filled) && ($0.passed || !passed) } }
            var changed = true
            while changed {
                changed = false
                for (number, body) in bodies.enumerated() where !trapping[number] {
                    let reaches = body.calls.contains { call in
                        call.needs != [] && (call.passed || !passed)
                            && call.callees.contains { usr in
                                (owners[usr] ?? []).contains { callee in
                                    (trapping[callee] || !call.handed && carrying?[callee] ?? false)
                                        && near.map { $0[body.module]?.contains(bodies[callee].module) ?? false } ?? true
                                }
                            }
                    }
                    if reaches {
                        trapping[number] = true
                        changed = true
                    }
                }
            }
            return trapping
        }

        func shown() -> [[Swift.Set<Swift.String>]] {
            var shown = bodies.map { body in
                body.found.filter { $0.kind != .unseen }.compactMap(\.shown)
            }
            var changed = true
            while changed {
                changed = false
                for (number, body) in bodies.enumerated() {
                    for call in body.calls {
                        for roots in reached(call, shown) where shown[number].count < 8 && !shown[number].contains(roots) {
                            shown[number].append(roots)
                            changed = true
                        }
                    }
                }
            }
            return shown
        }

        func reached(_ call: Rule.Trap.Found, _ shown: [[Swift.Set<Swift.String>]]) -> [Swift.Set<Swift.String>] {
            guard call.shown != nil, call.needs != [] else { return [] }
            return call.callees.flatMap { owners[$0] ?? [] }.flatMap { callee in
                shown[callee].compactMap { mapped($0, call, bodies[callee].parameters) }
            }
        }

        func mapped(
            _ roots: Swift.Set<Swift.String>,
            _ call: Rule.Trap.Found,
            _ parameters: [Swift.String]
        ) -> Swift.Set<Swift.String>? {
            var result: Swift.Set<Swift.String> = []
            for root in roots {
                let first = Swift.String(root.prefix { $0 != "." })
                let rest = root.dropFirst(first.count)
                if first == "self" {
                    guard let receiver = call.receiver else { return nil }
                    let key = "\(receiver)\(rest)"
                    guard !call.tested.contains(where: { $0 == key || $0.hasPrefix("\(key).") || key.hasPrefix("\($0).") }) else { return nil }
                    result.insert(key)
                } else {
                    guard let place = parameters.firstIndex(of: first), place < call.given.count, let given = call.given[place] else { return nil }
                    if given.count == 1, let one = given.first { result.insert("\(one)\(rest)") } else { result.formUnion(given) }
                }
            }
            return result
        }

        func callers() -> [Swift.Int: [(body: Swift.Int, call: Rule.Trap.Found)]] {
            var callers: [Swift.Int: [(body: Swift.Int, call: Rule.Trap.Found)]] = [:]
            for (number, body) in bodies.enumerated() {
                for call in body.calls where call.shown != nil {
                    for callee in call.callees.flatMap({ owners[$0] ?? [] }) { callers[callee, default: []].append((number, call)) }
                }
            }
            return callers
        }

        func entered(
            _ roots: Swift.Set<Swift.String>,
            _ number: Swift.Int,
            _ callers: [Swift.Int: [(body: Swift.Int, call: Rule.Trap.Found)]]
        ) -> Swift.Bool {
            var seen: [Swift.Int: Swift.Set<Swift.Set<Swift.String>>] = [:]
            var waiting = [(body: number, roots: roots)]
            while let next = waiting.popLast() {
                if next.roots.isEmpty || bodies[next.body].visible { return true }
                guard seen[next.body, default: []].insert(next.roots).inserted else { continue }
                for caller in callers[next.body] ?? [] {
                    if let given = mapped(next.roots, caller.call, bodies[next.body].parameters) { waiting.append((caller.body, given)) }
                }
            }
            return false
        }
    }

    extension Rule.Trap.Listing.Gathering {
        func near() -> [Swift.String: Swift.Set<Swift.String>] {
            imports.keys.reduce(into: [:]) { near, module in
                var seen: Swift.Set<Swift.String> = []
                var waiting = [module]
                while let next = waiting.popLast() {
                    if seen.insert(next).inserted { waiting += imports[next] ?? [] }
                }
                near[module] = seen
            }
        }

        func without(_ sites: [Swift.Int: Swift.Set<Rule.Trap.Spot>]) -> Self {
            var gathering = self
            for (number, spots) in sites {
                gathering.cleared[number, default: []].formUnion(spots)
                gathering.bodies[number].found.removeAll { spots.contains($0.spot) }
                gathering.bodies[number].calls.removeAll { spots.contains($0.spot) }
            }
            return gathering
        }

        func causes(_ callees: [Swift.Int], _ traps: [Swift.Bool]) -> [Rule.Trap.Site] {
            var causes: [Rule.Trap.Site] = []
            var seen: Swift.Set<Swift.Int> = []
            var level = callees
            while !level.isEmpty, causes.count < Rule.Trap.Listing.most {
                var next: [Swift.Int] = []
                for number in level where traps[number] && seen.insert(number).inserted {
                    causes += bodies[number].found.filter(\.traps).map { .init(body: number, spot: $0.spot) }
                    for call in bodies[number].calls where call.needs != [] {
                        if pending[number]?.contains(call.spot) ?? false {
                            causes.append(.init(body: number, spot: call.spot))
                        } else {
                            next += call.callees.flatMap { owners[$0] ?? [] }
                        }
                    }
                }
                level = next
            }
            return .init(causes.prefix(Rule.Trap.Listing.most))
        }

        func cause(_ site: Rule.Trap.Site, _ record: Rule.Trap.Listing.Record) -> Rule.Trap.Cause? {
            let body = bodies[site.body]
            guard let found = (body.found + body.calls).first(where: { $0.spot == site.spot }),
                let text = record.texts[.init(package: body.package, path: body.file)]
            else { return nil }
            let position = text.position(body.expanded ? 0 : found.expanded ? body.start : found.start)
            return .init(
                package: body.package,
                file: body.file,
                line: position.line,
                column: position.column,
                place: record.place(found, in: site.body)
            )
        }
    }
#endif
