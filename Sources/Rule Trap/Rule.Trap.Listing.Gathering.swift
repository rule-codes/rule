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
        }
    }

    extension Rule.Trap.Listing.Gathering {
        mutating func gather(_ module: Rule.Trap.Module) {
            let trees = module.files.map(\.tree)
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
                module: module.name,
                own: module.own,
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

        private func carrying(_ trapping: [Swift.Bool]) -> [Swift.Bool] {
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

        private func trapping(passed: Swift.Bool, carrying: [Swift.Bool]? = nil) -> [Swift.Bool] {
            var trapping = bodies.map { body in body.found.contains { (carrying == nil || !$0.carried) && ($0.kind != .unseen || $0.filled) && ($0.passed || !passed) } }
            var changed = true
            while changed {
                changed = false
                for (number, body) in bodies.enumerated() where !trapping[number] {
                    let reaches = body.calls.contains { call in
                        call.needs != [] && (call.passed || !passed)
                            && call.callees.contains { usr in
                                (owners[usr] ?? []).contains { trapping[$0] || !call.handed && carrying?[$0] ?? false }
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

        private func shown() -> [[Swift.Set<Swift.String>]] {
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

        private func callers() -> [Swift.Int: [(body: Swift.Int, call: Rule.Trap.Found)]] {
            var callers: [Swift.Int: [(body: Swift.Int, call: Rule.Trap.Found)]] = [:]
            for (number, body) in bodies.enumerated() {
                for call in body.calls where call.shown != nil {
                    for callee in call.callees.flatMap({ owners[$0] ?? [] }) { callers[callee, default: []].append((number, call)) }
                }
            }
            return callers
        }

        private func entered(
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

        private func digest(_ number: Swift.Int, _ texts: [Path::Path: Rule.Trap.Text], _ seen: inout Swift.Set<Swift.Int>) -> Swift.UInt64 {
            guard seen.insert(number).inserted else { return 0 }
            let body = bodies[number]
            var value = Self.hash(texts[body.file]?.quoted(body.start, body.end) ?? "")
            for call in body.calls {
                for symbol in call.callees {
                    for callee in owners[symbol] ?? [] { value = value &* 1_099_511_628_211 ^ digest(callee, texts, &seen) }
                }
            }
            return value
        }

        static func hash(_ text: Swift.String) -> Swift.UInt64 {
            text.utf8.reduce(14_695_981_039_346_656_037) { ($0 ^ Swift.UInt64($1)) &* 1_099_511_628_211 }
        }

        func listing(texts: [Path::Path: Rule.Trap.Text], reasons: [Rule.Reason]) -> Rule.Trap.Listing {
            let trapping = trapping(passed: true)
            let traps = self.trapping(passed: false)
            let carrying = carrying(trapping)
            let own = self.trapping(passed: false, carrying: carrying)
            let shown = shown()
            var judge = Rule.Trap.Listing.Judge(self, traps: traps, shown: shown)
            let callers = callers()
            let agreed = reasons.filter { $0.unagreed == nil }
            let safe = Swift.Set(agreed.filter { $0.claim == .safe }.map(\.place))
            let preconditions = Swift.Set(agreed.filter { $0.claim == .precondition }.map(\.place))
            var stated = bodies.map { body in
                body.found.contains(where: \.stated)
            }
            var recorded: Swift.Set<Swift.Int> = []
            var places: [Rule.Trap] = []
            var undecided: [Rule.Trap] = []
            var answered: [Rule.Trap] = []
            var seenPlaces: Swift.Set<Swift.String> = []
            for round in 0..<2 {
                places = []
                undecided = []
                answered = []
                seenPlaces = []
                for (number, body) in bodies.enumerated() where body.own {
                    guard let text = texts[body.file] else { continue }
                    let declaration = text.quoted(body.start, body.end)
                    var found = body.found.filter { !$0.carried }
                    for call in body.calls {
                        let callees = call.callees.flatMap { owners[$0] ?? [] }
                        if call.needs == [], recorded.isDisjoint(with: callees) { continue }
                        if call.idle, callees.allSatisfy({ !bodies[$0].own && (call.given.isEmpty || !stated[$0]) }) { continue }
                        if call.handed, call.vague || !callees.contains(where: { bodies[$0].own ? stated[$0] : own[$0] }) { continue }
                        let needs = callees.contains { bodies[$0].own && !call.vague ? stated[$0] || carrying[$0] : trapping[$0] }
                        let holds = callees.contains { !bodies[$0].own && !trapping[$0] && traps[$0] }
                        guard needs || holds else { continue }
                        let verdict = judge.verdict(on: call)
                        if verdict?.safe ?? false, recorded.isDisjoint(with: callees) { continue }
                        var place = call
                        let ways = verdict?.ways ?? reached(call, shown)
                        place.shown = ways.first { entered($0, number, callers) } ?? ways.first
                        let hidden = !needs && place.shown == nil
                        place.reason += hidden ? " holds a trap that no argument is seen to reach" : " has a precondition or can trap"
                        found.append(place)
                    }
                    for place in found.indices {
                        guard let roots = found[place].shown, !entered(roots, number, callers) else { continue }
                        found[place].shown = nil
                        found[place].reason += ", and no caller in the package is seen to hand on an untested value"
                    }
                    for one in found.sorted(by: { ($0.start, $0.kind.rawValue) < ($1.start, $1.kind.rawValue) }) {
                        let code = text.quoted(one.start, one.end)
                        if code.isEmpty { continue }
                        var beneath: Swift.UInt64 = 0
                        for symbol in one.callees {
                            var seen: Swift.Set<Swift.Int> = []
                            for callee in owners[symbol] ?? [] { beneath ^= digest(callee, texts, &seen) }
                        }
                        let offset = one.start - body.start
                        let spot = Rule.Reason.Place([body.file.description, body.name, one.kind.rawValue], code: [one.kind.rawValue, code, "\(offset)", declaration, "\(beneath)"])
                        guard seenPlaces.insert("\(body.file):\(one.start):\(one.end):\(one.kind.rawValue)").inserted else { continue }
                        let position = text.position(one.start)
                        let place = Rule.Trap(
                            kind: one.kind,
                            file: body.file,
                            line: position.line,
                            column: position.column,
                            code: code,
                            reason: one.reason,
                            place: spot
                        )
                        if safe.contains(spot) {
                            answered.append(place)
                        } else if one.shown != nil {
                            places.append(place)
                        } else {
                            undecided.append(place)
                        }
                        if round == 0, preconditions.contains(spot) {
                            stated[number] = true
                            recorded.insert(number)
                        }
                    }
                }
            }
            let order: (Rule.Trap, Rule.Trap) -> Swift.Bool = { ($0.file.description, $0.line, $0.column, $0.kind.rawValue) < ($1.file.description, $1.line, $1.column, $1.kind.rawValue) }
            return .init(places: places.sorted(by: order), undecided: undecided.sorted(by: order), answered: answered.sorted(by: order))
        }
    }
#endif
