#if Command
    import Git
    import Compiler
    import Compiler_Symbol_Graph
    package import Rule
    import Rule_Index
    import Text

    extension Rule.Required {
        struct Package {
            let isProduct: Swift.Bool
            let declared: [Declared]
            let facts: [Swift.String: [Swift.Int: [Fact]]]
            let places: [Swift.String: Swift.String]
            let parents: [Swift.String: Swift.String]
            let requirements: Swift.Set<Swift.String>
            let refinements: [Swift.String: Swift.Set<Swift.String>]
            let named: [Swift.String: Swift.Set<Swift.String>]
            let conformances: [Swift.String: [Swift.String: Swift.String]]
            let always: [Swift.String: Swift.Set<Swift.String>]
            let witnesses: [Swift.String: Swift.Set<Swift.String>]
            let kinds: [Swift.String: Swift.String]
            let repeated: Swift.Set<Swift.String>
            let sources: [Swift.String: Swift.String]
            let live: [Swift.String: Swift.String]
            let constructible: Swift.Set<Swift.String>
            let lawful: Swift.Set<Swift.String>
        }
    }

    extension Rule.Required.Package {
        init(_ input: Rule.Required.Input, laws: Rule.Required.Laws) {
            var declared: [Declared] = []
            var parents: [Swift.String: Swift.String] = [:]
            var requirements: Swift.Set<Swift.String> = []
            var conformances: [Swift.String: [Swift.String: Swift.String]] = [:]
            var always: [Swift.String: Swift.Set<Swift.String>] = [:]
            var kinds: [Swift.String: Swift.String] = [:]
            var seen: Swift.Set<Swift.String> = []
            let names = Dictionary(
                input.graphs.flatMap(\.symbols).map { ($0.identifier, $0.name) },
                uniquingKeysWith: { first, _ in first }
            )
            let root = "file://\(input.root)/"
            let extended = Dictionary(
                input.graphs.flatMap(\.relationships).filter { $0.kind == "extensionTo" }.map { ($0.source, $0.target) },
                uniquingKeysWith: { first, _ in first }
            )
            for graph in input.graphs {
                for symbol in graph.symbols where symbol.isDeclared {
                    guard symbol.location.hasPrefix(root), case let file = Swift.String(symbol.location.dropFirst(root.count)),
                        input.sources[file] != nil, let path = Git::Git.Path(rawValue: file), seen.insert(symbol.identifier).inserted
                    else { continue }
                    declared.append(.init(symbol: symbol, file: path, line: Swift.Int(symbol.line.underlying)))
                    kinds[symbol.identifier] = symbol.kind
                }
                for relationship in graph.relationships {
                    let owner = extended[relationship.source] ?? relationship.source
                    switch relationship.kind {
                    case "memberOf", "optionalRequirementOf": parents[relationship.source] = extended[relationship.target] ?? relationship.target

                    case "requirementOf":
                        parents[relationship.source] = relationship.target
                        requirements.insert(relationship.source)

                    case "conformsTo", "inheritsFrom":
                        let name = relationship.fallback.isEmpty ? names[relationship.target] ?? relationship.target : relationship.fallback
                        conformances[owner, default: [:]][relationship.target] = name
                        if relationship.requirements.isEmpty { always[owner, default: []].insert(relationship.target) }

                    default: continue
                    }
                }
            }
            var witnesses: [Swift.String: Swift.Set<Swift.String>] = [:]
            for file in input.sources.keys {
                for occurrence in input.records[file] ?? [] where occurrence.roles.contains(.definition) {
                    for relation in occurrence.relations where relation.roles.contains(.override) {
                        witnesses[occurrence.symbol.identifier, default: []].insert(relation.symbol.identifier)
                    }
                }
            }
            var named = laws.requirements
            for symbol in declared.map(\.symbol) where requirements.contains(symbol.identifier) {
                guard let parent = parents[symbol.identifier], let name = symbol.components.last else { continue }
                named[parent, default: []].insert(name.filter { $0 != "`" })
            }
            var places: [Swift.String: Swift.String] = [:]
            var sources: [Swift.String: Swift.String] = [:]
            var live: [Swift.String: Swift.String] = [:]
            for file in input.sources.keys {
                for target in input.targets {
                    guard let path = Git::Git.Path(rawValue: file), let place = target.place(of: path) else { continue }
                    places[file] = place
                    sources[place] = file
                    if let apart = target.place(of: path, suffix: " Live Tests") { live[apart] = file }
                }
            }
            self.init(
                isProduct: input.isProduct,
                declared: declared.sorted { ($0.file, $0.line, $0.symbol.identifier) < ($1.file, $1.line, $1.symbol.identifier) },
                facts: input.sources.mapValues { Dictionary(grouping: Rule.Required.facts(in: $0), by: \.line) },
                places: places,
                parents: parents,
                requirements: requirements,
                refinements: laws.refinements,
                named: named,
                conformances: conformances,
                always: always,
                witnesses: witnesses,
                kinds: kinds,
                repeated: Swift.Set(Dictionary(grouping: declared, by: \.symbol.name).filter { $0.value.count > 1 }.keys),
                sources: sources,
                live: live,
                constructible: Self.suffixes(of: declared.filter { Self.types.contains($0.symbol.kind) }.map(\.symbol.components)),
                lawful: laws.suites.values.reduce(into: []) { $0.formUnion($1) }
            )
        }
    }

    extension Rule.Required.Package {
        func isOwed(_ symbol: Compiler.Symbol) -> Swift.Bool {
            guard symbol.access == "public" || symbol.access == "open" || isProduct && symbol.access == "package" else { return false }
            guard !symbol.spi, !symbol.availability.contains("unavailable") else { return false }
            return !symbol.components.contains { $0.hasPrefix("_") && $0.dropFirst().first?.isLetter == true }
        }

        func fact(_ entry: Declared) -> Rule.Required.Fact? {
            let name = Rule.Required.base(entry.symbol.components.last ?? "")
            return facts[entry.file.description]?[entry.line]?.first { $0.name == name }
        }

        func isThin(_ fact: Rule.Required.Fact) -> Swift.Bool {
            guard let construction = fact.construction else { return false }
            if construction.isOfDeclaredType { return true }
            return construction.isOfOpaqueType && !constructible.contains(construction.built.joined(separator: "."))
        }

        static func suffixes(of paths: [[Swift.String]]) -> Swift.Set<Swift.String> {
            var found: Swift.Set<Swift.String> = []
            for path in paths {
                let plain = path.map { $0.filter { $0 != "`" } }
                for start in plain.indices { found.insert(plain[start...].joined(separator: ".")) }
            }
            return found
        }

        func isLawful(_ identifier: Swift.String) -> Swift.Bool {
            ["s:S", "s:s"].contains(where: identifier.hasPrefix) || lawful.contains(identifier)
        }

        func requirement(_ entry: Declared) -> [Rule.Required.Owed] {
            let symbol = entry.symbol
            let met = Swift.Set(witnesses.filter { $0.value.contains(symbol.identifier) }.keys).union([symbol.identifier])
            let isSuited = parents[symbol.identifier].map(isLawful) ?? false
            if !isSuited, symbol.components.last == "body", Rule.Required.Conformance.isRendered(symbol.components.dropLast().joined(separator: ".")) {
                return []
            }
            let owed = Rule.Required.Owed(
                symbol.name,
                isSuited ? .law : .example,
                .use(met),
                isSuited ? " of the protocol, which refers to every requirement" : ", on one value that conforms to the protocol",
                file: entry.file,
                line: entry.line
            )
            return [owed]
        }

        func throwing(_ error: Swift.String) -> Swift.Set<Swift.String> {
            guard let name = declared.first(where: { $0.symbol.identifier == error })?.symbol.components.last else { return [] }
            let found = declared.filter { entry in
                guard requirements.contains(entry.symbol.identifier),
                    let thrown = entry.symbol.declaration.firstRange(of: "throws(")
                else { return false }
                let type = entry.symbol.declaration[thrown.upperBound...].prefix { $0 != ")" }
                return type.split(separator: ".").last.map { $0 == name } ?? false
            }
            return Swift.Set(found.map(\.symbol.identifier))
        }

        func implementers(of need: Rule.Required.Need) -> Swift.Set<Swift.String> {
            let wanted: Swift.Set<Swift.String> =
                switch need {
                case .use(let any): any.intersection(requirements)
                case .refusal(_, let error): throwing(error)
                default: []
                }
            guard !wanted.isEmpty else { return [] }
            let protocols = Swift.Set(wanted.compactMap { parents[$0] })
            let enclosing = Swift.Set(protocols.compactMap { parents[$0] })
            let stores = declared.filter { entry in
                let identifier = entry.symbol.identifier
                if witnesses[identifier]?.isDisjoint(with: wanted) == false { return true }
                if conformances[identifier]?.keys.contains(where: protocols.contains) == true { return true }
                return entry.symbol.kind == "init" && parents[identifier].map(enclosing.contains) == true
            }
            return Swift.Set(stores.compactMap { places[$0.file.description] })
        }

        func conformance(of symbol: Compiler.Symbol) -> [(identifier: Swift.String, name: Swift.String)] {
            let witness = symbol.identifier
            guard let type = parents[witness], kinds[type] != "protocol", let known = conformances[type] else { return [] }
            var found: [(identifier: Swift.String, name: Swift.String)] = []
            for requirement in witnesses[witness] ?? [] {
                let owner = known.filter { requirement.hasPrefix($0.key) }.max { $0.key.utf8.count < $1.key.utf8.count }
                if let owner, !found.contains(where: { $0.identifier == owner.key }) { found.append((owner.key, owner.value)) }
            }
            if found.isEmpty, let name = symbol.components.last?.filter({ $0 != "`" }), symbol.kind != "func.op" || isUniform(symbol) {
                found = known.filter { named[$0.key]?.contains(name) == true }.map { (identifier: $0.key, name: $0.value) }
            }
            let bases = found.filter { entry in
                let covered = Rule.Required.Laws.closure(of: [entry.identifier], in: refinements)
                return !found.contains { $0.identifier != entry.identifier && covered.contains($0.identifier) }
            }
            return bases.sorted { $0.name < $1.name }
        }

        func isUniform(_ symbol: Compiler.Symbol) -> Swift.Bool {
            let signature = symbol.signature
            guard let open = signature.firstIndex(of: "("), let close = signature.lastIndex(of: ")"), open < close else { return false }
            let types = signature[signature.index(after: open)..<close].split(separator: ",").map { $0.drop { $0 != ":" } }
            return types.allSatisfy { $0 == types[0] }
        }

        func isError(_ type: Swift.String) -> Swift.Bool { always[type]?.contains("s:s5ErrorP") == true }

        func result(_ symbol: Compiler.Symbol) -> Swift.String? {
            let signature = symbol.signature
            guard let start = Rule.Required.Suite.arrow(in: signature) ?? signature.firstRange(of: ":")?.upperBound,
                let open = signature[start...].firstIndex(of: "<"), let close = signature[open...].firstIndex(of: ">")
            else { return nil }
            return Swift.String(signature[signature.index(after: open)..<close])
        }

        func isRendered(_ symbol: Compiler.Symbol) -> Swift.Bool {
            if Rule.Required.Conformance.isStatement(symbol.declaration) { return true }
            guard let type = result(symbol) else { return false }
            if conformances[type]?.values.contains(where: Rule.Required.Conformance.isRendered) == true { return true }
            return conformances.values.contains { $0[type].map(Rule.Required.Conformance.isRendered) == true }
        }

        func owed() -> [Rule.Required.Owed] {
            var owed: [Rule.Required.Owed] = []
            var constants: [Swift.String: [Declared]] = [:]
            var laws: [Swift.String: (type: Swift.String, conformance: (identifier: Swift.String, name: Swift.String), members: [Declared])] = [:]
            var written: Swift.Set<Swift.String> = []
            var shown: [Swift.String: [Declared]] = [:]
            for entry in declared where isOwed(entry.symbol) {
                let symbol = entry.symbol
                let parent = parents[symbol.identifier]
                switch symbol.kind {
                case "method", "type.method", "func", "func.op", "init", "property", "type.property", "var", "subscript", "type.subscript":
                    if requirements.contains(symbol.identifier) {
                        owed += requirement(entry)
                        continue
                    }
                    guard let fact = fact(entry), result(symbol) != "s:s5NeverO" else { continue }
                    switch fact.body {
                    case .absent, .stored, .assigning: continue

                    case .constant where conformance(of: symbol).isEmpty:
                        guard witnesses[symbol.identifier] == nil else { continue }
                        constants["\(parent ?? "")\n\(entry.file)", default: []].append(entry)

                    case .written, .constant:
                        let conformances = conformance(of: symbol)
                        let isThin = isThin(fact)
                        let shared = conformances.filter { entry in
                            switch Rule.Required.Conformance.kind(of: entry.name) {
                            case .example: false
                            case .law: isLawful(entry.identifier)
                            case .snapshot: !isThin
                            case .trip, .refusal: true
                            }
                        }
                        if let parent, !shared.isEmpty {
                            for conformance in shared {
                                let key = "\(parent)\n\(conformance.identifier)"
                                written.insert(key)
                                laws[key, default: (parent, conformance, [])].members.append(entry)
                            }
                            continue
                        }
                        let isUnlawful = conformances.contains { entry in
                            Rule.Required.Conformance.kind(of: entry.name) == .law && !isLawful(entry.identifier)
                        }
                        if isThin || isUnlawful && fact.delegation != nil || isProduct && fact.delegation == .forwarding { continue }
                        if let parent, isUnlawful, fact.name == "body" {
                            owed.append(.init(spelled(symbol), .example, .type(parent), ", through the type", file: entry.file, line: entry.line))
                            continue
                        }
                        if isRendered(symbol) {
                            shown["\(parent ?? "")\n\(entry.file)\n\(fact.name)", default: []].append(entry)
                            continue
                        }
                        owed += single(entry, fact: fact, requirements: conformances.isEmpty ? [] : witnesses[symbol.identifier] ?? [])
                    }

                case "deinit":
                    guard let parent, fact(entry)?.body == .written else { continue }
                    owed.append(.init(symbol.name, .example, .type(parent), ", by the effect it has", file: entry.file, line: entry.line))

                case "macro":
                    owed.append(.init(symbol.name, .example, .use([symbol.identifier]), file: entry.file, line: entry.line))

                case "enum.case":
                    guard let parent, isError(parent) else { continue }
                    owed.append(
                        .init(
                            symbol.name,
                            .refusal,
                            .refusal(symbol.identifier, error: parent),
                            "make a call fail with \(symbol.name) and expect that case",
                            file: entry.file,
                            line: entry.line
                        )
                    )

                default: continue
                }
            }
            for entry in declared where entry.symbol.kind == "enum" && isOwed(entry.symbol) {
                let type = entry.symbol.identifier
                let known = conformances[type] ?? [:]
                let raw = known["s:SY"] != nil && !written.contains("\(type)\ns:SY")
                let ordered = known["s:SL"] != nil && !written.contains("\(type)\ns:SL")
                let cases = Swift.Set(declared.filter { $0.symbol.kind == "enum.case" && parents[$0.symbol.identifier] == type }.map(\.symbol.identifier))
                guard raw || ordered, !cases.isEmpty else { continue }
                let detail = raw ? "all its cases and raw values" : "all its cases, in order,"
                owed.append(.init(entry.symbol.name, .snapshot, .all(cases, listed: type), detail, file: entry.file, line: entry.line))
            }
            for entries in constants.values {
                guard let first = entries.first else { continue }
                let owner = first.symbol.components.dropLast().joined(separator: ".")
                let names = entries.map { $0.symbol.components.last ?? "" }.joined(separator: ", ")
                let needed = Swift.Set(entries.map(\.symbol.identifier))
                let name = "\(owner.isEmpty ? "" : owner + ": ")\(names)"
                owed.append(.init(name, .snapshot, .all(needed, listed: nil), "all these constants", file: first.file, line: first.line))
            }
            for entries in shown.values where !isProduct {
                guard let first = entries.first else { continue }
                let any = Swift.Set(entries.map(\.symbol.identifier))
                owed.append(.init(first.symbol.name, .snapshot, .shown(any), first.symbol.name, file: first.file, line: first.line))
            }
            var pictured: Swift.Set<Swift.String> = []
            for law in laws.values.sorted(by: { $0.conformance.name < $1.conformance.name }) {
                guard let first = law.members.first else { continue }
                if Rule.Required.Conformance.kind(of: law.conformance.name) == .snapshot, !pictured.insert(law.type).inserted { continue }
                let owner = first.symbol.components.dropLast().joined(separator: ".")
                let name = "\(owner): \(law.conformance.name)"
                let kind = Rule.Required.Conformance.kind(of: law.conformance.name)
                if kind == .snapshot, isProduct { continue }
                let need: Rule.Required.Need =
                    switch kind {
                    case .trip: .trip(type: law.type, conformance: law.conformance.identifier)
                    case .snapshot: .shown([law.type])
                    case .example, .law, .refusal: .law(type: law.type, conformance: law.conformance.identifier)
                    }
                let detail = kind == .snapshot ? owner : " of \(law.conformance.name) for \(owner)"
                owed.append(.init(name, kind, need, detail, file: first.file, line: first.line))
            }
            return owed.sorted { ($0.file, $0.line, $0.declaration, $0.kind.spelled) < ($1.file, $1.line, $1.declaration, $1.kind.spelled) }
        }

        func spelled(_ symbol: Compiler.Symbol) -> Swift.String {
            guard repeated.contains(symbol.name), !symbol.requirements.isEmpty else { return symbol.name }
            return "\(symbol.name) where \(symbol.requirements.joined(separator: ", "))"
        }

        func single(_ entry: Declared, fact: Rule.Required.Fact, requirements: Swift.Set<Swift.String>) -> [Rule.Required.Owed] {
            let symbol = entry.symbol
            let uses = requirements.union([symbol.identifier])
            let name = spelled(symbol)
            var owed: [Rule.Required.Owed] = [
                .init(
                    name,
                    .example,
                    fact.isSettable ? .set(symbol.identifier) : .use(uses),
                    fact.isSettable ? ", and set it and read it back" : "",
                    file: entry.file,
                    line: entry.line
                )
            ]
            if fact.isFailable {
                owed.append(
                    .init(name, .refusal, .absent(symbol.identifier), "give it an input it refuses and expect nil", file: entry.file, line: entry.line)
                )
            }
            return owed
        }
    }

    extension Rule.Required.Package {
        func refers(_ test: Rule.Required.Test, to type: Swift.String) -> Swift.Bool {
            if test.uses.contains(type) { return true }
            let isOwn = kinds[type] != nil
            return test.uses.contains { parents[$0] == type || isOwn && $0.hasPrefix(type) }
        }

        func enclosing(_ type: Swift.String) -> [Swift.String] {
            var found = [type]
            while let next = parents[found.last ?? type], !found.contains(next) { found.append(next) }
            return found
        }

        func covers(_ test: Rule.Required.Test, _ type: Swift.String, _ conformance: Swift.String, laws: Rule.Required.Laws) -> Swift.Bool {
            let iterators = ["s:St": "s:ST", "s:ScI": "s:Sci"]
            let covering = test.uses.compactMap { laws.suites[$0] }
            if covering.contains(where: { $0.contains(conformance) }), refers(test, to: type) { return true }
            guard let sequence = iterators[conformance], covering.contains(where: { $0.contains(sequence) }) else { return false }
            return enclosing(type).contains { refers(test, to: $0) }
        }

        func meets(_ need: Rule.Required.Need, _ test: Rule.Required.Test, laws: Rule.Required.Laws) -> Swift.Bool {
            switch need {
            case .use(let any): return !any.isDisjoint(with: test.uses)
            case .set(let one): return test.uses.contains(one) && test.writes.contains(one)
            case .type(let type): return refers(test, to: type)
            case .absent(let one): return test.uses.contains(one) && test.refuses

            case .all(let every, let listed):
                if every.isSubset(of: test.uses) { return true }
                guard let listed else { return false }
                return test.words.contains("allCases") && refers(test, to: listed)

            case .refusal(let one, let error):
                guard test.uses.contains(one) else { return false }
                return !failing(test, error: error).isEmpty

            case .law(let type, let conformance): return covers(test, type, conformance, laws: laws)

            case .trip(let type, let conformance):
                if covers(test, type, conformance, laws: laws) { return true }
                guard refers(test, to: type) else { return false }
                return !test.words.isDisjoint(with: Self.out) && !test.words.isDisjoint(with: Self.back)

            case .shown(let any): return test.compares && any.contains { test.uses.contains($0) || kinds[$0] != nil && refers(test, to: $0) }
            }
        }

        static let out: Swift.Set<Swift.String> = ["encode", "encoded", "serialize", "serialized", "print", "rawValue", "description"]
        static let back: Swift.Set<Swift.String> = ["decode", "decoded", "parse", "parsed", "init"]

        func failing(_ test: Rule.Required.Test, error: Swift.String) -> [Swift.String] {
            let throwing = declared.filter {
                $0.symbol.signature.firstRange(of: "throws") != nil && test.uses.contains($0.symbol.identifier)
                    && parents[$0.symbol.identifier] != error
            }
            if !throwing.isEmpty { return throwing.map(\.file.rawValue) }
            let outside = test.uses.contains { identifier in
                Rule.Required.Suite.isCandidate(identifier) && kinds[identifier] == nil && !identifier.hasPrefix(error)
                    && identifier.last.map { "FZcp".contains($0) } == true
            }
            return outside ? [""] : []
        }

        func homes(of owed: Rule.Required.Owed) -> (Rule.Required.Test) -> Swift.Bool {
            let implementing = implementers(of: owed.need)
            let place = places[owed.file.description]
            let apart = live.filter { $0.value == owed.file.description }.map(\.key)
            return { test in
                if test.file.description == place || apart.contains(test.file.description) || implementing.contains(test.file.description) { return true }
                guard case .refusal(_, let error) = owed.need else { return false }
                return failing(test, error: error).contains { places[$0] == test.file.description }
            }
        }

        func strays(_ tests: [Rule.Required.Test], meeting: Swift.Set<Rule.Required.Test>) -> [Rule.Required.Stray] {
            let byFile = Dictionary(grouping: declared, by: \.file).mapValues { Swift.Set($0.map(\.symbol.identifier)) }
            return tests.compactMap { test in
                if meeting.contains(test) { return nil }
                if test.file.components.dropFirst().first?.hasSuffix(" Journeys") == true { return nil }
                guard let source = sources[test.file.description] ?? live[test.file.description] else { return .init(test: test, source: nil) }
                let own = Git::Git.Path(rawValue: source).flatMap { byFile[$0] } ?? []
                if !own.isDisjoint(with: test.uses) { return nil }
                let made = test.uses.contains { used in kinds[used] == nil && own.contains { kinds[$0].map(Self.types.contains) == true && used.hasPrefix($0) } }
                return made ? nil : .init(test: test, source: source)
            }
        }

        static let types: Swift.Set<Swift.String> = ["struct", "enum", "class", "protocol"]
    }
#endif
