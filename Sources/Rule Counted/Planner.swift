#if Command
    package import Rule

    private struct Planner {
        let declarations: [Rule.Counted.Declaration]
        let shapes: [Swift.String: Rule.Counted.Shape]
        let types: Rule.Counted.Types
        var excluded: Swift.Set<Swift.String> = []
        var spent: Swift.Set<Swift.String> = []
        var values: [Rule.Counted.Plan.Value] = []
        var made: [Swift.String: Swift.String] = [:]
        var imports: Swift.Set<Swift.String> = []
        let owners: Swift.Set<Swift.String>
        let known: Swift.Set<Swift.String>
        let sources: [Swift.String: [Rule.Counted.Declaration]]
        let declared: Swift.Set<Swift.String>
        let renamed: Swift.Set<Swift.String>
        var conforming: [Rule.Counted.Standard.Candidate]?
        var boxing: Swift.Set<Swift.String> = []
        var making: Swift.Set<Swift.String> = []
        var building: Swift.Set<Swift.String> = []
        var makers: [Swift.String: [Rule.Counted.Declaration]]?
        let given: [Swift.String: (type: Swift.String, expression: Swift.String)]
        let names: Rule.Counted.Names
        var size: Swift.Int?
        var sizedParameters = 0
        var unsizable: Swift.String?

        init(declarations all: [Rule.Counted.Declaration], types: Rule.Counted.Types) {
            let declarations = all.filter { !$0.isExcluded }
            self.declarations = declarations
            self.shapes = types.shapes
            self.types = types
            let spelled = Swift.Set(declarations.compactMap { $0.owner.map { Planner.key(of: $0) } })
            self.owners = Swift.Set(spelled.map(types.canonical))
            self.renamed = Swift.Set(spelled.filter { types.canonical($0) != $0 }.map(types.canonical))
            self.known = Swift.Set(types.declarations.compactMap { $0.owner.map { types.canonical(Planner.key(of: $0)) } }).subtracting(owners)
            self.sources = Swift.Dictionary(grouping: declarations + types.declarations.filter { !$0.isExcluded }) {
                $0.owner.map { types.canonical(Planner.key(of: $0)) } ?? ""
            }
            var given: [Swift.String: (type: Swift.String, expression: Swift.String)] = [:]
            for (type, expression) in types.values { given[Rule.Counted.plain(type)] = (type, expression) }
            self.given = given
            self.declared = Swift.Set((self.owners.union(self.known).union(types.shapes.keys)).map { Rule.Counted.plain($0) })
            self.names = .init(declarations)
        }
    }

    private struct Reason: Swift.Error {
        let text: Swift.String
    }

    private struct Binding {
        var types: [Swift.String: Swift.String] = [:]
        var associated: [Swift.String: [Swift.String: Swift.String]] = [:]
        var owner: Swift.String?
        var isProtocol = false
        var protocolName: Swift.String?
        var chosen: [Swift.String] = []
        var stated: [Swift.String: Swift.String] = [:]
    }

    extension Binding {
        static let seal = "Sealed::"

        var sealed: Self {
            var copy = self
            for parameter in chosen { copy.types[parameter] = Self.seal + parameter }
            copy.types.merge(stated) { _, stated in stated }
            guard let owner else { return copy }
            if isProtocol {
                copy.owner = copy.types["Self"] ?? owner
                return copy
            }
            let seals = Swift.Dictionary(
                (chosen + stated.keys.sorted()).compactMap { parameter in
                    types[parameter].map { (Rule.Counted.normalized($0), stated[parameter] ?? Self.seal + parameter) }
                },
                uniquingKeysWith: { first, _ in first }
            )
            let components = Planner.components(of: owner).map { component in
                let (name, arguments) = Planner.stripped(component)
                guard !arguments.isEmpty else { return component }
                let sealed = arguments.map { seals[Rule.Counted.normalized($0)] ?? $0 }
                return "\(name)<\(sealed.joined(separator: ", "))>"
            }
            copy.owner = components.joined(separator: ".")
            return copy
        }

        func unsealed(_ type: Swift.String) -> Swift.String {
            guard type.contains(Self.seal) else { return type }
            return Planner.substitute(type, bases: true) { path in
                guard path.hasPrefix(Self.seal) else { return nil }
                return named(Swift.String(path.dropFirst(Self.seal.count)))
            }
        }

        func named(_ written: Swift.String) -> Swift.String? {
            let name = Swift.String(written.prefix { $0 != "." })
            let member = Swift.String(written.dropFirst(name.count + 1))
            return types[name].map { associated[name]?[member] ?? $0 + written.dropFirst(name.count) }
        }
    }

    private struct Written {
        var expression: Swift.String
        var uses: [Swift.String]
        var expected: Swift.Int
        var setup: [Swift.String]
    }

    extension Rule.Counted {
        package static func plan(_ declarations: [Declaration], shapes: [Swift.String: Shape] = [:]) -> Plan {
            plan(declarations, types: .init(shapes: shapes))
        }

        package static func plan(_ declarations: [Declaration], types: Types, spent: Swift.Set<Swift.String> = []) -> Plan {
            var planner = Planner(declarations: declarations, types: types)
            planner.spent = spent
            return planner.plan()
        }

        static func expected(_ declaration: Declaration) -> Swift.Int {
            expected(kind: declaration.kind, isOfClass: declaration.isOfClass, result: declaration.result)
        }

        static func expected(kind: Declaration.Kind, isOfClass: Swift.Bool, result: Swift.String?) -> Swift.Int {
            if kind == .initializer, isOfClass { return 1 }
            guard let result = result.map(Self.normalized) else { return 0 }
            return made(result)
        }

        static func bound(_ expected: Swift.Int) -> Swift.String {
            switch expected {
            case 0: "no allocation"
            case 1: "at most one allocation"
            default: "at most \(expected) allocations"
            }
        }

        static func made(_ type: Swift.String) -> Swift.Int {
            let type = Rule.Counted.unqualified(type).trimmingPrefix(while: \.isWhitespace)
            let trimmed = Swift.String(type.reversed().drop(while: \.isWhitespace).reversed())
            if trimmed == "String" { return 1 }
            if trimmed.hasPrefix("["), trimmed.hasSuffix("]") {
                let element = (Planner.split(Swift.String(trimmed.dropFirst().dropLast()), on: ":").last ?? "").trimmed
                return element.hasPrefix("[") ? 1 + made(element) : 1
            }
            if trimmed.hasPrefix("[") { return 1 }
            if trimmed == "Mirror" { return 3 }
            for prefix in ["Array<", "ContiguousArray<", "Set<", "Dictionary<"] where trimmed.hasPrefix(prefix) { return 1 }
            if trimmed.hasSuffix("?") { return made(Swift.String(trimmed.dropLast())) }
            for (open, close) in [("Optional<", ">"), ("Result<", ">"), ("(", ")")] {
                guard trimmed.hasPrefix(open), trimmed.hasSuffix(close),
                    let parts = Self.parts(Swift.String(trimmed.dropFirst(open.count).dropLast()))
                else { continue }
                return open == "(" ? parts.reduce(0) { $0 + made(Self.unlabeled($1)) } : parts.first.map(made) ?? 0
            }
            return 0
        }

        static func parts(_ list: Swift.String) -> [Swift.String]? {
            var parts: [Swift.String] = []
            var part = ""
            var depth = 0
            var previous: Character?
            for character in list {
                defer { previous = character }
                switch character {
                case ">" where previous == "-":
                    break

                case "<", "[", "(":
                    depth += 1

                case ">", "]", ")":
                    guard depth > 0 else { return nil }
                    depth -= 1

                case "," where depth == 0:
                    parts.append(part)
                    part = ""
                    continue

                default:
                    break
                }
                part.append(character)
            }
            parts.append(part)
            return depth == 0 ? parts : nil
        }

        static func unlabeled(_ part: Swift.String) -> Swift.String {
            let label = part.trimmingPrefix(while: \.isWhitespace).prefix { $0.isLetter || $0.isNumber || $0 == "_" }
            let rest = part.trimmingPrefix(while: \.isWhitespace).dropFirst(label.count)
            guard !label.isEmpty, rest.first == ":" else { return part }
            return Swift.String(rest.dropFirst())
        }

        static func normalized(_ type: Swift.String) -> Swift.String {
            type.replacing("Swift::", with: "").replacing("Swift.", with: "")
        }

        static let standardNames: Swift.Set<Swift.String> = [
            "Int", "Int8", "Int16", "Int32", "Int64", "Int128", "UInt", "UInt8", "UInt16", "UInt32", "UInt64", "UInt128",
            "Double", "Float", "Bool", "Void", "String", "Substring", "Character", "StaticString", "Unicode", "Array",
            "ContiguousArray", "ArraySlice", "Set", "Dictionary", "Optional", "Result", "Range", "ClosedRange", "Never",
            "Hasher", "SystemRandomNumberGenerator", "CancellationError", "Slice", "IndexingIterator", "Error",
        ]

        package static func qualified(_ type: Swift.String) -> Swift.String {
            let characters = Swift.Array(type)
            var result = ""
            var index = 0
            while index < characters.count {
                let character = characters[index]
                guard character.isLetter || character == "_" else {
                    result.append(character)
                    index += 1
                    continue
                }
                let start = index
                while index < characters.count, characters[index].isLetter || characters[index].isNumber || characters[index] == "_" { index += 1 }
                let word = Swift.String(characters[start..<index])
                let before = start > 0 ? characters[start - 1] : nil
                let selector = index + 1 < characters.count && characters[index] == ":" && characters[index + 1] == ":"
                let qualifies = standardNames.contains(word) && before != "." && before != ":" && before != "`" && !selector
                result += qualifies ? "Swift.\(word)" : word
            }
            return result
        }

        static func unqualified(_ type: Swift.String) -> Swift.String {
            var result = ""
            var word = ""
            var index = type.startIndex
            while index < type.endIndex {
                let character = type[index]
                if character.isLetter || character.isNumber || character == "_" {
                    word.append(character)
                } else if character == ":", type[index...].hasPrefix("::") {
                    word = ""
                    index = type.index(index, offsetBy: 2)
                    continue
                } else {
                    result += word
                    word = ""
                    result.append(character)
                }
                index = type.index(after: index)
            }
            return normalized(result + word)
        }
    }

    extension Planner {

        mutating func plan() -> Rule.Counted.Plan {
            var calls: [Rule.Counted.Plan.Call] = []
            var refusals: [Rule.Counted.Refusal] = []
            var expressions: [Swift.String: Rule.Counted.Declaration] = [:]
            var tests: Swift.Set<Swift.String> = []
            for declaration in declarations where declaration.kind != .enumCase && !declaration.stored {
                if let reason = declaration.refusal {
                    refusals.append(.init(declaration: entry(declaration), reason: reason))
                    continue
                }
                var outcome = call(for: declaration)
                if case .success(let written) = outcome, let other = expressions[written.key] {
                    outcome = distinct(declaration, from: other)
                    if case .success(let again) = outcome, expressions[again.key] != nil {
                        outcome = .failure(same(declaration, as: other))
                    }
                }
                switch outcome {
                case .failure(let refusal):
                    refusals.append(refusal)

                case .success(let written):
                    let (expression, expected) = (written.expression, written.expected)
                    expressions[written.key] = declaration
                    let base =
                        declaration.spelled.replacing("`", with: "")
                        + " makes \(Rule.Counted.bound(expected))"
                    var test = base
                    var index = 2
                    while !tests.insert(test).inserted {
                        test = "\(base) \(index)"
                        index += 1
                    }
                    calls.append(
                        .init(
                            test: test,
                            expression: expression,
                            expected: expected,
                            uses: written.uses,
                            declaration: entry(declaration),
                            setup: written.setup
                        )
                    )
                }
            }
            let (growth, unsized) = growth(of: calls, tests: &tests)
            return .init(values: values, calls: calls, refusals: refusals, imports: imports.sorted(), growth: growth, unsized: unsized)
        }

        mutating func growth(
            of calls: [Rule.Counted.Plan.Call],
            tests: inout Swift.Set<Swift.String>
        ) -> (growth: [Rule.Counted.Plan.Growth], unsized: [Rule.Counted.Refusal]) {
            var grown: [Rule.Counted.Plan.Growth] = []
            var unsized: [Rule.Counted.Refusal] = []
            let planned = Swift.Set(calls.map(\.declaration))
            for declaration in declarations where declaration.kind != .enumCase && !declaration.stored && declaration.refusal == nil {
                guard planned.contains(entry(declaration)), !declaration.isLiteral else { continue }
                var written: [Written] = []
                var measured = true
                for count in [Rule.Counted.Growth.size, 2 * Rule.Counted.Growth.size] {
                    (size, sizedParameters, unsizable) = (count, 0, nil)
                    defer { size = nil }
                    guard case .success(let result) = call(for: declaration) else {
                        measured = false
                        break
                    }
                    if let reason = unsizable, sizedParameters == 0 {
                        unsized.append(.init(declaration: entry(declaration), reason: reason))
                        measured = false
                        break
                    }
                    if sizedParameters == 0 {
                        measured = false
                        break
                    }
                    written.append(result)
                }
                guard measured, written.count == 2 else { continue }
                let base = declaration.spelled.replacing("`", with: "") + " grows with its input"
                var test = base
                var index = 2
                while !tests.insert(test).inserted {
                    test = "\(base) \(index)"
                    index += 1
                }
                grown.append(
                    .init(
                        test: test,
                        declaration: entry(declaration),
                        small: .init(expression: written[0].expression, uses: written[0].uses, setup: written[0].setup),
                        large: .init(expression: written[1].expression, uses: written[1].uses, setup: written[1].setup)
                    )
                )
            }
            return (grown, unsized)
        }

        mutating func distinct(
            _ declaration: Rule.Counted.Declaration,
            from other: Rule.Counted.Declaration
        ) -> Swift.Result<Written, Rule.Counted.Refusal> {
            let refusal = same(declaration, as: other)
            guard let mine = declaration.owner.flatMap({ frame(of: $0).protocolName }),
                let theirs = other.owner.flatMap({ frame(of: $0).protocolName }), mine != theirs
            else { return .failure(refusal) }
            let saved = excluded
            excluded = [theirs]
            defer { excluded = saved }
            guard case .success(let written) = call(for: declaration) else { return .failure(refusal) }
            return .success(written)
        }

        func same(_ declaration: Rule.Counted.Declaration, as other: Rule.Counted.Declaration) -> Rule.Counted.Refusal {
            .init(
                declaration: entry(declaration),
                reason: Rule.Counted.Refusal.same,
                detail: entry(other)
            )
        }

        mutating func call(for declaration: Rule.Counted.Declaration) -> Swift.Result<Written, Rule.Counted.Refusal> {
            let binding: Binding
            let opened = opened(distinguished(closed(declaration)))
            switch bind(opened) {
            case .success(let bound): binding = bound
            case .failure(let reason): return .failure(.init(declaration: entry(declaration), reason: reason.text))
            }
            let rewrite = rewriting(opened, binding: binding)
            let isOperator = [.infixOperator, .prefixOperator, .postfixOperator].contains(declaration.kind)
            guard let made = arguments(for: opened.parameters, rewrite: rewrite, depth: 0, avoiding: nil, labeled: !isOperator, call: true)
            else {
                let missing = opened.parameters.first { !$0.defaulted && $0.closure == nil && value(probing: rewrite($0.type)) == nil }
                return .failure(.init(declaration: entry(declaration), reason: "no value for a parameter of type \(missing.map { rewrite($0.type) } ?? "a closure's result")"))
            }
            let arguments = made.arguments
            let list = arguments.joined(separator: ", ")
            let owner = binding.owner ?? declaration.owner ?? ""
            let attempt = (declaration.throwing ? "try? " : "") + (declaration.isAsync ? "await " : "")
            let result = declaration.kind == .initializer ? owner : declaration.result.map(rewrite)
            if declaration.kind != .initializer, let result, isNonescapable(result) {
                return .failure(.init(declaration: entry(declaration), reason: "returns a nonescapable value, which a count cannot keep"))
            }
            let isOfClass = declaration.isOfClass || declaration.owner.flatMap { shapes[Planner.key(of: $0)]?.isClass } == true
            let expected = Rule.Counted.expected(kind: declaration.kind, isOfClass: isOfClass, result: result)
            var uses = made.uses
            var setup = made.setup
            var expression: Swift.String
            switch declaration.kind {
            case .initializer:
                expression = "\(attempt)\(owner)(\(list))"

            case .staticFunction:
                expression = "\(attempt)\(owner).\(declaration.name)(\(list))"

            case .staticProperty:
                expression = "\(attempt)\(owner).\(declaration.name)"

            case .freeFunction:
                expression = "\(attempt)\(declaration.name)(\(list))"

            case .instanceFunction, .instanceProperty, .instanceSubscript:
                guard let receiver = value(of: selecting(owner), depth: 0) else {
                    return .failure(.init(declaration: entry(declaration), reason: "no value of \(declaration.owner ?? owner) to call it on"))
                }
                var base = "Self.\(receiver)"
                if declaration.isMutating {
                    setup.insert("var copy = Self.\(receiver)", at: 0)
                    base = "copy"
                }
                switch declaration.kind {
                case .instanceFunction: expression = "\(attempt)\(base).\(declaration.name)(\(list))"
                case .instanceSubscript: expression = "\(attempt)\(base)[\(list)]"
                default: expression = "\(attempt)\(base).\(declaration.name)"
                }
                uses = [receiver] + uses

            case .staticSubscript:
                expression = "\(attempt)\(owner)[\(list)]"

            case .infixOperator:
                guard arguments.count == 2 else { return .failure(.init(declaration: entry(declaration), reason: "an operator with defaulted operands")) }
                expression = "\(attempt)(\(arguments[0]) \(declaration.name) \(arguments[1]))"

            case .prefixOperator:
                guard arguments.count == 1 else { return .failure(.init(declaration: entry(declaration), reason: "an operator with defaulted operands")) }
                expression = "\(attempt)(\(declaration.name)\(arguments[0]))"

            case .postfixOperator:
                guard arguments.count == 1 else { return .failure(.init(declaration: entry(declaration), reason: "an operator with defaulted operands")) }
                expression = "\(attempt)(\(arguments[0])\(declaration.name))"

            case .enumCase:
                return .failure(.init(declaration: entry(declaration), reason: "a case"))
            }
            if !declaration.generics.isEmpty, let written = declaration.result, let result, result != "Void", result != "()", !Planner.isOpaque(result) {
                let result = Rule.Counted.qualified(rewrite(reachable(written, declaration: declaration, binding: binding)))
                expression = declaration.throwing ? "((\(expression)) as \(result)?)" : "(\(expression) as \(result))"
            }
            return .success(.init(expression: expression, uses: uses, expected: expected, setup: setup))
        }

        mutating func arguments(
            for parameters: [Rule.Counted.Parameter],
            rewrite: (Swift.String) -> Swift.String,
            depth: Swift.Int,
            avoiding: Swift.String?,
            labeled: Swift.Bool = true,
            call: Swift.Bool = false,
            length: Swift.Int? = nil
        ) -> (arguments: [Swift.String], uses: [Swift.String], setup: [Swift.String])? {
            var uses: [Swift.String] = []
            var arguments: [Swift.String] = []
            var setup: [Swift.String] = []
            for (position, parameter) in parameters.enumerated() where !parameter.defaulted || Self.isPassed(at: position, of: parameters) {
                let label = labeled ? parameter.label.map { "\($0): " } ?? "" : ""
                if let closure = parameter.closure {
                    let result = rewrite(closure.result)
                    let head = closure.arity == 0 ? "" : " " + Swift.Array(repeating: "_", count: closure.arity).joined(separator: ", ") + " in"
                    if result == "Void" || result == "()" {
                        arguments.append("\(label){\(head) }")
                        continue
                    }
                    guard let name = value(of: result, depth: depth + 1) else { return nil }
                    uses.append(name)
                    arguments.append("\(label){\(head) Self.\(name) }")
                    continue
                }
                let type = rewrite(parameter.type)
                if let avoiding, own(Planner.key(of: expanded(type) ?? type)) == avoiding { return nil }
                var chosen: Swift.String?
                if let length, Planner.isArray(type), case .name(let name) = sized(type, count: length, depth: depth) { chosen = name }
                if call, let count = size, depth == 0 {
                    switch sized(type, count: count, depth: depth) {
                    case .not: break

                    case .name(let name):
                        chosen = name
                        sizedParameters += 1

                    case .cannot(let reason): unsizable = unsizable ?? reason
                    }
                }
                guard let name = chosen ?? value(of: type, depth: depth) else { return nil }
                uses.append(name)
                if parameter.isInout {
                    guard call else { return nil }
                    let variable = "argument\(setup.count + 1)"
                    let room = Planner.isArray(type) ? "; \(variable).reserveCapacity(4096)" : ""
                    setup.append("var \(variable) = Self.\(name)\(room)")
                    arguments.append(labeled ? "\(label)&\(variable)" : variable)
                    continue
                }
                arguments.append("\(label)Self.\(name)")
            }
            return (arguments, uses, setup)
        }

        static func isPassed(at position: Swift.Int, of parameters: [Rule.Counted.Parameter]) -> Swift.Bool {
            guard parameters[position].label == nil else { return false }
            let next = parameters[(position + 1)...].first { !$0.defaulted }
            return next.map { $0.label == nil } ?? false
        }

        func closed(_ declaration: Rule.Counted.Declaration) -> Rule.Counted.Declaration {
            let generics = declaration.generics + (declaration.owner.map { frame(of: $0).components.flatMap(\.parameters) } ?? [])
            let parameters = declaration.parameters.map { parameter in
                guard parameter.defaulted, let result = parameter.closure?.result, result.hasSuffix("?"),
                    generics.contains(Swift.String(result.dropLast()))
                else { return parameter }
                return .init(label: parameter.label, type: parameter.type, defaulted: false, closure: parameter.closure, isInout: parameter.isInout)
            }
            return parameters == declaration.parameters ? declaration : declaration.taking(parameters)
        }

        func distinguished(_ declaration: Rule.Counted.Declaration) -> Rule.Counted.Declaration {
            guard [.initializer, .staticFunction, .instanceFunction, .freeFunction].contains(declaration.kind) else { return declaration }
            let owner = declaration.owner.map { types.canonical(Planner.key(of: $0)) } ?? ""
            let labels = declaration.parameters.map { $0.label ?? "_" }
            let required = declaration.parameters.filter { !$0.defaulted }.map { $0.label ?? "_" }
            let rivals = (sources[owner] ?? []).filter { other in
                other.kind == declaration.kind && other.name == declaration.name
                    && other.parameters.filter { !$0.defaulted }.map { $0.label ?? "_" } == required
                    && other.parameters.map { $0.label ?? "_" } != labels
            }
            var unsettled = rivals.map { Swift.Set($0.parameters.map { $0.label ?? "_" }) }
            var parameters = declaration.parameters
            for position in parameters.indices where parameters[position].defaulted {
                let parameter = parameters[position]
                guard let label = parameter.label, unsettled.contains(where: { !$0.contains(label) }) else { continue }
                unsettled.removeAll { !$0.contains(label) }
                parameters[position] = .init(label: label, type: parameter.type, defaulted: false, isInout: parameter.isInout)
            }
            return parameters == declaration.parameters ? declaration : declaration.taking(parameters)
        }

        mutating func value(probing type: Swift.String) -> Swift.String? {
            let saved = (values, made)
            defer { (values, made) = saved }
            return value(of: type, depth: 0)
        }
    }

    extension Planner {
        func frame(
            of owner: Swift.String
        ) -> (
            components: [(name: Swift.String, parameters: [Swift.String], given: [Swift.String])],
            requirements: [Rule.Counted.Requirement],
            protocolName: Swift.String?
        ) {
            var normalized = Rule.Counted.unqualified(owner)
            let standard = owner.hasPrefix("Swift::") || owner.hasPrefix("Swift.") || shapes[normalized] == nil
            if Rule.Counted.Standard.protocols.contains(normalized), standard {
                return (components: [], requirements: [.init(subject: "Self", protocols: [normalized])], protocolName: normalized)
            }
            let (base, arguments) = Planner.stripped(normalized)
            if let primaries = Rule.Counted.Standard.primaries[base], primaries.count == arguments.count, shapes[base] == nil {
                let same = Swift.zip(primaries, arguments).map { Rule.Counted.Requirement(subject: "Self.\($0)", same: $1.trimmed) }
                return (components: [], requirements: [.init(subject: "Self", protocols: [base])] + same, protocolName: base)
            }
            if let own = resolve(protocol: owner, from: nil), types.protocols[own] != nil {
                return (components: [], requirements: [.init(subject: "Self", protocols: [own])], protocolName: own)
            }
            normalized = types.canonical(normalized)
            var components: [(name: Swift.String, parameters: [Swift.String], given: [Swift.String])] = []
            var requirements: [Rule.Counted.Requirement] = []
            var path = ""
            for component in Planner.components(of: normalized) {
                let (name, given) = Planner.stripped(component)
                path = path.isEmpty ? name : "\(path).\(name)"
                let shape = shapes[path] ?? (components.isEmpty ? Rule.Counted.Standard.generics[path] : nil)
                let parameters = shape?.parameters ?? []
                requirements += shape?.requirements ?? []
                if given.count == parameters.count {
                    for (parameter, argument) in zip(parameters, given) { requirements.append(.init(subject: parameter, same: argument)) }
                }
                components.append((name, parameters, given.count == parameters.count ? [] : given))
            }
            return (components: components, requirements: requirements, protocolName: nil)
        }

        mutating func bind(_ declaration: Rule.Counted.Declaration) -> Swift.Result<Binding, Reason> {
            guard let owner = declaration.owner else {
                return solve(parameters: declaration.generics, requirements: declaration.requirements.flatMap { resolved($0, from: nil) })
            }
            let frame = frame(of: owner)
            let ownerParameters = frame.protocolName == nil ? frame.components.flatMap(\.parameters) : ["Self"]
            let parameters = ownerParameters + declaration.generics
            let isProtocol = frame.protocolName != nil
            let itself = frame.components.map { component in
                let arguments = component.parameters + component.given
                return arguments.isEmpty ? component.name : "\(component.name)<\(arguments.joined(separator: ", "))>"
            }.joined(separator: ".")
            let requirements =
                frame.requirements.flatMap { resolved($0, from: owner) }
                + declaration.requirements.flatMap { requirement in
                    resolved(
                        .init(
                            subject: Planner.subject(requirement.subject, parameters: parameters, protocol: isProtocol),
                            protocols: requirement.protocols,
                            same: isProtocol ? requirement.same : requirement.same.map { Planner.owned($0, by: itself) }
                        ),
                        from: owner
                    )
                }
            var binding: Binding
            switch solve(parameters: parameters, requirements: requirements) {
            case .success(let solved): binding = solved
            case .failure(let reason): return .failure(reason)
            }
            if frame.protocolName != nil {
                binding.owner = binding.types["Self"]
                binding.isProtocol = true
            } else if !ownerParameters.isEmpty {
                let prefix = owner.hasPrefix("Swift.") ? "Swift." : ""
                binding.owner =
                    prefix
                    + frame.components.map { component in
                        let arguments = component.parameters.compactMap { binding.types[$0] } + component.given
                        return arguments.isEmpty ? component.name : "\(component.name)<\(arguments.joined(separator: ", "))>"
                    }.joined(separator: ".")
            }
            return .success(binding)
        }

        static func owned(_ type: Swift.String, by owner: Swift.String) -> Swift.String {
            substitute(type, bases: true) { path in
                guard path == "Self" || path.hasPrefix("Self.") else { return nil }
                return owner + path.dropFirst(4)
            }
        }

        static func subject(_ subject: Swift.String, parameters: [Swift.String], protocol isProtocol: Swift.Bool) -> Swift.String {
            let normalized = Rule.Counted.normalized(subject)
            if isProtocol {
                if normalized == "Self" || normalized.hasPrefix("Self.") { return normalized }
                let first = normalized.split(separator: ".").first.map(Swift.String.init) ?? normalized
                return parameters.contains(first) ? normalized : "Self.\(normalized)"
            }
            return normalized.hasPrefix("Self.") ? Swift.String(normalized.dropFirst(5)) : normalized
        }

        mutating func solve(parameters: [Swift.String], requirements: [Rule.Counted.Requirement]) -> Swift.Result<Binding, Reason> {
            var binding = Binding()
            var pending = parameters
            let bySubject = Dictionary(grouping: requirements) { Rule.Counted.normalized($0.subject) }
            for _ in 0...parameters.count {
                var waiting: [Swift.String] = []
                for parameter in pending {
                    let own = bySubject[parameter] ?? []
                    let sames = own.compactMap(\.same)
                    if let same = sames.first(where: { $0 != Rule.Counted.Requirement.unstated }) ?? sames.first {
                        var unbound = false
                        _ = Planner.substitute(same) { path in
                            let first = Swift.String(path.split(separator: ".").first ?? "")
                            if parameters.contains(first), binding.types[first] == nil, first != parameter { unbound = true }
                            return nil
                        }
                        if unbound {
                            waiting.append(parameter)
                            continue
                        }
                        let stated = Planner.substitute(same) { path in
                            let head = Swift.String(path.prefix { $0 != "." })
                            return binding.chosen.contains(head) ? Binding.seal + path : binding.stated[path] ?? binding.named(path)
                        }
                        let concrete = binding.unsealed(stated)
                        binding.types[parameter] = concrete
                        binding.stated[parameter] = stated
                        binding.associated[parameter] = Planner.candidate(spelled: concrete)?.associated ?? [:]
                        continue
                    }
                    let protocols = Swift.Set(own.flatMap(\.protocols))
                    var associated: [Swift.String: (protocols: Swift.Set<Swift.String>, same: Swift.String?)] = [:]
                    var unbound = false
                    for requirement in requirements {
                        let subject = Rule.Counted.normalized(requirement.subject)
                        guard subject.hasPrefix("\(parameter).") else { continue }
                        let name = Swift.String(subject.dropFirst(parameter.count + 1))
                        var entry = associated[name] ?? ([], nil)
                        entry.protocols.formUnion(requirement.protocols)
                        if let same = requirement.same {
                            let first = Swift.String(same.split(separator: ".").first ?? "")
                            if first != parameter, parameters.contains(first), binding.types[first] == nil,
                                !(bySubject[first] ?? []).contains(where: { $0.same != nil })
                            {
                                unbound = true
                            }
                            entry.same = Planner.substitute(same, binding.named)
                        }
                        associated[name] = entry
                    }
                    if unbound {
                        waiting.append(parameter)
                        continue
                    }
                    guard let (concrete, types) = choose(protocols: protocols, associated: associated, depth: 0) else {
                        let named = protocols.sorted().joined(separator: " & ")
                        return .failure(Reason(text: named.isEmpty ? "no known type meets the requirements on \(parameter)'s associated types" : "no known type conforms to \(named)"))
                    }
                    binding.types[parameter] = concrete
                    binding.associated[parameter] = types
                    binding.chosen.append(parameter)
                }
                if waiting.isEmpty { return .success(binding) }
                pending = waiting
            }
            return .failure(Reason(text: "generic parameters that are the same as each other in a loop"))
        }

        mutating func choose(
            protocols: Swift.Set<Swift.String>,
            associated: [Swift.String: (protocols: Swift.Set<Swift.String>, same: Swift.String?)],
            depth: Swift.Int
        ) -> (Swift.String, [Swift.String: Swift.String])? {
            guard depth < 3 else { return nil }
            if conforming == nil { conforming = conformers }
            candidates: for candidate in Rule.Counted.Standard.candidates + (conforming ?? [])
            where protocols.isSubset(of: candidate.protocols) && candidate.protocols.isDisjoint(with: excluded) {
                var element = "Int"
                if candidate.spelled.hasSuffix("<E>") {
                    let wanted = associated["Element"]
                    let needed = protocols.reduce(into: Swift.Set<Swift.String>()) { $0.formUnion(candidate.needs[$1] ?? []) }
                    if let same = wanted?.same {
                        element = Rule.Counted.normalized(same)
                        guard needed.isEmpty || conformance(of: element).map({ needed.isSubset(of: $0.protocols) }) == true else { continue }
                    } else if case let every = needed.union(wanted?.protocols ?? []), !every.isEmpty {
                        guard let (chosen, _) = choose(protocols: every, associated: [:], depth: depth + 1) else { continue }
                        element = chosen
                    }
                }
                let spelled = candidate.spelled.replacing("<E>", with: "<\(element)>")
                if !Rule.Counted.Standard.candidates.contains(candidate), value(probing: spelled) == nil { continue }
                let types = candidate.associated.mapValues { $0 == "E" ? element : $0.replacing("<E>", with: "<\(element)>") }
                for (name, wanted) in associated {
                    guard let type = types[name] else { continue candidates }
                    if let same = wanted.same, Rule.Counted.normalized(same) != Rule.Counted.normalized(type) { continue candidates }
                    if !wanted.protocols.isEmpty, !(Planner.candidate(spelled: type).map { wanted.protocols.isSubset(of: $0.protocols) } ?? false) {
                        continue candidates
                    }
                }
                return (spelled, types)
            }
            return failing(protocols: protocols, associated: associated)
        }

        func failing(
            protocols: Swift.Set<Swift.String>,
            associated: [Swift.String: (protocols: Swift.Set<Swift.String>, same: Swift.String?)]
        ) -> (Swift.String, [Swift.String: Swift.String])? {
            guard protocols.contains("AsyncSequence"), protocols.isSubset(of: Rule.Counted.Standard.sequence.protocols),
                associated.keys.allSatisfy({ $0 == "Element" || $0 == "Failure" }),
                associated.values.allSatisfy(\.protocols.isEmpty), let failure = associated["Failure"]?.same
            else { return nil }
            let element = Rule.Counted.normalized(associated["Element"]?.same ?? "Int")
            let thrown = Rule.Counted.normalized(failure)
            return ("\(Rule.Counted.Standard.failing)<\(element), \(thrown)>", ["Element": element, "Failure": thrown])
        }

        mutating func conformance(of type: Swift.String) -> Rule.Counted.Standard.Candidate? {
            if conforming == nil { conforming = conformers }
            let normalized = Rule.Counted.normalized(type)
            if let standard = Planner.candidate(spelled: type) {
                guard let extended = conforming?.first(where: { $0.spelled == normalized }) else { return standard }
                return .init(
                    spelled: normalized,
                    protocols: standard.protocols.union(extended.protocols),
                    associated: standard.associated.merging(extended.associated) { first, _ in first },
                    needs: standard.needs
                )
            }
            if let exact = conforming?.first(where: { $0.spelled == normalized }) { return exact }
            guard let (base, arguments) = Planner.generic(normalized), arguments.count == 1,
                let generic = conforming?.first(where: { $0.spelled == "\(base)<E>" })
            else { return nil }
            let element = arguments[0]
            let given = generic.needs.isEmpty ? [] : conformance(of: element)?.protocols ?? []
            return .init(
                spelled: normalized,
                protocols: generic.protocols.filter { given.isSuperset(of: generic.needs[$0] ?? []) },
                associated: generic.associated.mapValues { $0 == "E" ? element : $0.replacing("<E>", with: "<\(element)>") }
            )
        }

        static func candidate(spelled type: Swift.String) -> Rule.Counted.Standard.Candidate? {
            let normalized = Rule.Counted.normalized(type)
            if let found = Rule.Counted.Standard.candidates.first(where: { $0.spelled == normalized }) { return found }
            guard let (base, arguments) = Planner.generic(normalized), arguments.count == 1,
                let generic = Rule.Counted.Standard.candidates.first(where: { $0.spelled == "\(base)<E>" })
            else { return nil }
            let element = arguments[0]
            return .init(
                spelled: "\(base)<\(element)>",
                protocols: generic.protocols,
                associated: generic.associated.mapValues { $0 == "E" ? element : $0.replacing("<E>", with: "<\(element)>") }
            )
        }

        func resolve(protocol name: Swift.String, from scope: Swift.String?, through followed: Swift.Set<Swift.String> = []) -> Swift.String? {
            let plain = Rule.Counted.plain(name)
            let selected = name.contains("::")
            var path = selected ? [] : scope.map { Planner.key(of: Rule.Counted.plain($0)).split(separator: ".").map(Swift.String.init) } ?? []
            while true {
                let full = (path + [plain]).joined(separator: ".")
                if types.protocols[full] != nil { return full }
                if let alias = types.aliases[full], !followed.contains(full), Rule.Counted.plain(alias.type) != full {
                    return resolve(protocol: alias.type, from: alias.scope, through: followed.union([full]))
                }
                if path.isEmpty { return nil }
                path.removeLast()
            }
        }

        func resolved(_ requirement: Rule.Counted.Requirement, from scope: Swift.String?) -> [Rule.Counted.Requirement] {
            var associated: [Rule.Counted.Requirement] = []
            let protocols = requirement.protocols.map { written in
                let (name, arguments) = Planner.stripped(written)
                guard !arguments.isEmpty else { return resolve(protocol: written, from: scope) ?? written }
                let found = resolve(protocol: name, from: scope) ?? Rule.Counted.plain(name)
                guard let primaries = types.primaries[found] ?? Rule.Counted.Standard.primaries[found], primaries.count == arguments.count
                else { return written }
                for (primary, argument) in zip(primaries, arguments) {
                    associated.append(.init(subject: "\(requirement.subject).\(primary)", same: argument.trimmed))
                }
                return found
            }
            return [.init(subject: requirement.subject, protocols: protocols, same: requirement.same.map(selecting))] + associated.map(selecting)
        }

        func lineage(_ name: Swift.String) -> Swift.Set<Swift.String> {
            var found: Swift.Set<Swift.String> = [name]
            var pending = [name]
            while let next = pending.popLast() {
                for inherited in types.protocols[next] ?? [] {
                    let full = resolve(protocol: inherited, from: next) ?? Rule.Counted.normalized(inherited)
                    if found.insert(full).inserted { pending.append(full) }
                }
            }
            return found
        }

        var conformers: [Rule.Counted.Standard.Candidate] {
            var protocols: [Swift.String: Swift.Set<Swift.String>] = [:]
            var associated: [Swift.String: [Swift.String: Swift.String]] = [:]
            var needs: [Swift.String: [Swift.String: Swift.Set<Swift.String>]] = [:]
            var order: [Swift.String] = []
            for conformance in types.conformances {
                let base = types.canonical(Planner.key(of: conformance.type))
                let parameters = shapes[base]?.parameters ?? Rule.Counted.Standard.generics[base]?.parameters ?? []
                let required = (shapes[base]?.requirements ?? Rule.Counted.Standard.generics[base]?.requirements ?? []) + conformance.requirements
                var arguments: [Swift.String] = []
                let bySubject = Dictionary(grouping: required) { Rule.Counted.normalized($0.subject) }
                let open =
                    parameters == ["Element"] && Rule.Counted.Standard.generics[base] != nil
                    && !(bySubject["Element"] ?? []).contains { $0.same != nil }
                for parameter in parameters {
                    if open {
                        arguments.append("E")
                        continue
                    }
                    let own = bySubject[parameter] ?? []
                    if let same = own.compactMap(\.same).first {
                        arguments.append(Rule.Counted.normalized(same))
                        continue
                    }
                    guard let chosen = argument(for: parameter, meeting: required, in: base, given: zip(parameters, arguments)) else { break }
                    arguments.append(chosen)
                }
                guard arguments.count == parameters.count else { continue }
                let spelled = arguments.isEmpty ? conformance.type : "\(base)<\(arguments.joined(separator: ", "))>"
                var conformed: Swift.Set<Swift.String> = ["Copyable", "Escapable"]
                for name in conformance.protocols {
                    if let own = resolve(protocol: name, from: conformance.scope) {
                        conformed.formUnion(lineage(own))
                    } else {
                        conformed.insert(Rule.Counted.normalized(name))
                    }
                }
                let given = Planner.candidate(spelled: spelled)?.protocols ?? []
                let needed =
                    open
                    ? Swift.Set((bySubject["Element"] ?? []).flatMap(\.protocols).compactMap { resolve(protocol: $0, from: conformance.scope) })
                    : []
                for name in conformed.subtracting(given).subtracting(["Copyable", "Escapable"]) {
                    needs[spelled, default: [:]][name] = needs[spelled]?[name].map { $0.isEmpty || needed.isEmpty ? [] : $0 } ?? needed
                }
                conformed.formUnion(given)
                if base == "ArraySlice" || base == "ContiguousArray", let array = Planner.candidate(spelled: "Array<Int>") {
                    conformed.formUnion(array.protocols)
                }
                if base == "Optional", let wrapped = arguments.first, let standard = Planner.candidate(spelled: wrapped) {
                    conformed.formUnion(standard.protocols.intersection(Rule.Counted.Standard.common))
                }
                if protocols[spelled] == nil { order.append(spelled) }
                associated[spelled, default: [:]].merge(zip(parameters, arguments)) { first, _ in first }
                associated[spelled, default: [:]].merge(aliased(in: base, parameters: parameters, arguments: arguments)) { first, _ in first }
                protocols[spelled, default: []].formUnion(conformed)
            }
            return order.compactMap { spelled in
                guard let conformed = protocols[spelled], conformed.contains(where: { types.protocols[$0] != nil }) else { return nil }
                let needed = (needs[spelled] ?? [:]).filter { !$0.value.isEmpty }
                return .init(spelled: spelled, protocols: conformed, associated: associated[spelled] ?? [:], needs: needed)
            }.partitioned { $0.needs.isEmpty }
        }

        func argument(
            for parameter: Swift.String,
            meeting requirements: [Rule.Counted.Requirement],
            in scope: Swift.String,
            given: some Swift.Sequence<(Swift.String, Swift.String)>
        ) -> Swift.String? {
            let given = Swift.Dictionary(given) { first, _ in first }
            var protocols: Swift.Set<Swift.String> = []
            var members: [Swift.String: Swift.String] = [:]
            for requirement in requirements {
                let subject = Rule.Counted.normalized(requirement.subject)
                if subject == parameter { protocols.formUnion(requirement.protocols.map(Rule.Counted.normalized)) }
                guard subject.hasPrefix("\(parameter)."), let same = requirement.same else { continue }
                let written = Planner.substitute(Rule.Counted.normalized(same)) { given[$0] }
                members[Swift.String(subject.dropFirst(parameter.count + 1))] = Planner.qualified(written, from: scope, among: types.aliases, declared: declared)
            }
            for candidate in Rule.Counted.Standard.candidates where protocols.isSubset(of: candidate.protocols) {
                let element = members["Element"]
                guard element != nil || !candidate.spelled.contains("<") else { continue }
                let filled = { (type: Swift.String) in
                    guard let element else { return type }
                    return type == "E" ? element : type.replacing("<E>", with: "<\(element)>")
                }
                guard members.allSatisfy({ name, same in candidate.associated[name].map(filled) == same }) else { continue }
                return filled(candidate.spelled)
            }
            return nil
        }

        func aliased(in base: Swift.String, parameters: [Swift.String], arguments: [Swift.String]) -> [Swift.String: Swift.String] {
            let prefix = "\(Rule.Counted.plain(base))."
            var found: [Swift.String: Swift.String] = [:]
            for (name, alias) in types.aliases where name.hasPrefix(prefix) && !name.dropFirst(prefix.count).contains(".") {
                found[Swift.String(name.dropFirst(prefix.count))] = Planner.substitute(Rule.Counted.normalized(alias.type)) { path in
                    parameters.firstIndex(of: path).map { arguments[$0] }
                }
            }
            return found
        }

        func reachable(_ type: Swift.String, declaration: Rule.Counted.Declaration, binding: Binding) -> Swift.String {
            guard !binding.isProtocol, let owner = binding.owner ?? declaration.owner else { return type }
            let components = Planner.components(of: owner)
            return Planner.substitute(type, bases: true) { path in
                guard !path.contains("::"), let first = path.split(separator: ".", omittingEmptySubsequences: false).first,
                    !first.isEmpty, binding.types[Swift.String(first)] == nil
                else { return nil }
                for count in (1...components.count).reversed() {
                    let scope = components.prefix(count).joined(separator: ".")
                    if types.names("\(Planner.key(of: scope)).\(first)") { return "\(scope).\(path)" }
                }
                return nil
            }
        }

        static func rewrite(_ type: Swift.String, declaration: Rule.Counted.Declaration, binding: Binding) -> Swift.String {
            let owner = declaration.owner.map(Rule.Counted.unqualified)
            return substitute(type) { path in
                if path.hasSuffix(".Type"), path.count > 5 {
                    let base = Swift.String(path.dropLast(5))
                    return "\(rewrite(base, declaration: declaration, binding: binding)).Type"
                }
                let normalized = Rule.Counted.unqualified(path)
                if let owner, let concrete = binding.owner {
                    if normalized == owner { return concrete }
                    if normalized.hasPrefix("\(owner).") {
                        let rest = Swift.String(normalized.dropFirst(owner.count + 1))
                        if binding.isProtocol { return binding.associated["Self"]?[rest] }
                        return "\(concrete).\(rest)"
                    }
                }
                let parts = normalized.split(separator: ".").map(Swift.String.init)
                if let type = binding.types[parts[0]] {
                    if parts.count == 1 { return type }
                    if parts.count == 2 { return binding.associated[parts[0]]?[parts[1]] ?? "\(type).\(parts[1])" }
                    return nil
                }
                if binding.isProtocol, parts.count == 1 { return binding.associated["Self"]?[parts[0]] }
                return nil
            }
        }
    }

    extension Planner {
        static func selected(_ type: Swift.String) -> Swift.Bool { type.prefix { $0 != "<" }.contains("::") }

        func exact(_ spelled: Swift.String) -> Swift.String? {
            let key = types.canonical(spelled)
            return owners.contains(key) || known.contains(key) ? key : nil
        }

        func own(_ spelled: Swift.String) -> Swift.String? {
            let key = types.canonical(spelled)
            for names in [owners, known] {
                if names.contains(key) { return key }
                let ending = names.filter { $0.hasSuffix(".\(key)") }
                if !ending.isEmpty { return ending.count == 1 ? ending.first : nil }
            }
            return nil
        }

        mutating func value(of type: Swift.String, depth: Swift.Int) -> Swift.String? {
            let written = type.trimmed
            let normalized = Rule.Counted.normalized(written)
            if let name = made[normalized] { return name }
            if let stated = stated(normalized) {
                return made(normalized, type: stated.type, expression: stated.expression, uses: [])
            }
            guard depth < 8 else { return nil }
            if normalized.hasPrefix("any "), !normalized.contains("->") {
                return existential(written: written, depth: depth)
            }
            if normalized.hasSuffix("?") {
                guard let wrapped = value(of: Swift.String(written.dropLast()), depth: depth) else { return nil }
                let type = typeOf(wrapped)
                let optional = type.hasPrefix("any ") ? "(\(type))?" : "\(type)?"
                return made(normalized, type: optional, expression: "Self.\(wrapped)", uses: [wrapped])
            }
            if normalized.hasSuffix(".Type") {
                return made(normalized, type: written, expression: "\(written.dropLast(5)).self", uses: [])
            }
            if let literal = Rule.Counted.Standard.literals[normalized] {
                return made(normalized, type: written, expression: literal, uses: [])
            }
            if !types.shadowing.contains(where: { written.contains("\($0.value)::\($0.key)") }), let atom = Rule.Counted.Standard.atom(written) {
                return made(normalized, type: written, expression: atom, uses: [])
            }
            if let (base, arguments) = Planner.generic(normalized), !declared.contains(base) {
                if base == "AsyncStream", arguments.count == 1 {
                    return made(normalized, type: written, expression: "\(Rule.Counted.qualified(written)) { $0.finish() }", uses: [])
                }
                if base == Rule.Counted.Standard.failing {
                    return made(normalized, type: written, expression: "\(Rule.Counted.qualified(written))()", uses: [])
                }
            }
            if normalized.hasPrefix("("), normalized.hasSuffix(")"), !normalized.contains("->") {
                let parts = Planner.split(Swift.String(written.dropFirst().dropLast()), on: ",")
                if parts.count == 1, parts[0].hasPrefix("any ") { return value(of: parts[0], depth: depth) }
                guard parts.count > 1 else { return nil }
                var names: [Swift.String] = []
                var elements: [Swift.String] = []
                var types: [Swift.String] = []
                for part in parts {
                    let labelled = Planner.split(part, on: ":")
                    let label = labelled.count == 2 ? "\(labelled[0]): " : ""
                    guard let name = value(of: labelled.last ?? part, depth: depth + 1) else { return nil }
                    names.append(name)
                    elements.append("\(label)Self.\(name)")
                    types.append("\(label)\(typeOf(name))")
                }
                return made(normalized, type: "(\(types.joined(separator: ", ")))", expression: "(\(elements.joined(separator: ", ")))", uses: names)
            }
            if normalized.hasPrefix("["), normalized.hasSuffix("]") {
                let inside = Swift.String(written.dropFirst().dropLast())
                let parts = Planner.split(inside, on: ":")
                if parts.count == 1 {
                    guard let element = value(of: parts[0], depth: depth + 1) else { return nil }
                    return made(normalized, type: "[\(typeOf(element))]", expression: "[Self.\(element)]", uses: [element])
                }
                guard parts.count == 2, let key = value(of: parts[0], depth: depth + 1), let item = value(of: parts[1], depth: depth + 1) else { return nil }
                return made(normalized, type: "[\(typeOf(key)): \(typeOf(item))]", expression: "[Self.\(key): Self.\(item)]", uses: [key, item])
            }
            if let (base, arguments) = Planner.generic(normalized), Rule.Counted.Standard.generics[base] != nil {
                return standard(base: base, arguments: Planner.generic(written)?.1 ?? arguments, written: written, depth: depth)
            }
            if let target = expanded(written) {
                return aliased(written, to: target, depth: depth)
            }
            return own(written: written, depth: depth)
        }

        mutating func aliased(_ written: Swift.String, to target: Swift.String, depth: Swift.Int) -> Swift.String? {
            let normalized = Rule.Counted.normalized(written)
            if let atom = Rule.Counted.Standard.atom(target) {
                return made(normalized, type: written, expression: atom, uses: [])
            }
            guard let name = value(of: target, depth: depth + 1) else { return nil }
            return made(normalized, type: written, expression: "Self.\(name)", uses: [name])
        }

        func expanded(_ type: Swift.String) -> Swift.String? {
            let components = Planner.components(of: Rule.Counted.normalized(type.trimmed))
            let whole = components.map { Planner.stripped($0).0 }.joined(separator: ".")
            guard !declared.contains(Rule.Counted.plain(whole)) else { return nil }
            for count in (1...components.count).reversed() {
                let given = Planner.stripped(components[count - 1]).1
                let path = components.prefix(count).map { Planner.stripped($0).0 }.joined(separator: ".")
                let key = Rule.Counted.plain(path)
                guard !declared.contains(key), let alias = types.aliases[key] else { continue }
                let parameters = types.generic[key] ?? []
                guard given.count == parameters.count else { continue }
                let named = Swift.Dictionary(Swift.zip(parameters, given)) { first, _ in first }
                let written = named.isEmpty ? alias.type : Planner.substitute(Rule.Counted.normalized(alias.type), bases: true) { named[$0] }
                let target =
                    enclosed(written, under: Swift.Array(components.prefix(count - 1)))
                    ?? Planner.qualified(Rule.Counted.normalized(written), from: alias.scope, among: types.aliases, declared: declared)
                guard Planner.key(of: target) != key else { return nil }
                return ([target] + components.dropFirst(count)).joined(separator: ".")
            }
            return nil
        }

        func enclosed(_ target: Swift.String, under enclosing: [Swift.String]) -> Swift.String? {
            let written = enclosing.joined(separator: ".")
            let first = target.prefix { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "`" }
            guard written.contains("<") else { return nil }
            var given: [Swift.String: Swift.String] = [:]
            var path = ""
            for component in enclosing {
                let (name, arguments) = Planner.stripped(component)
                path = path.isEmpty ? name : "\(path).\(name)"
                let parameters = shapes[path]?.parameters ?? []
                if parameters.count == arguments.count { given.merge(zip(parameters, arguments)) { _, inner in inner } }
            }
            let normalized = Rule.Counted.normalized(target)
            let bound = Planner.substitute(normalized, bases: true) { given[$0] }
            if declared.contains(Rule.Counted.plain("\(Planner.key(of: written)).\(first)")) { return "\(written).\(bound)" }
            return bound == normalized ? nil : bound
        }

        func selecting(_ requirement: Rule.Counted.Requirement) -> Rule.Counted.Requirement {
            .init(subject: requirement.subject, protocols: requirement.protocols, same: requirement.same.map(selecting))
        }

        func selecting(_ type: Swift.String) -> Swift.String {
            let shadowing = types.shadowing
            guard !shadowing.isEmpty else { return type }
            return Planner.substitute(type, bases: true) { path in shadowing[path].map { "\($0)::\(path)" } }
        }

        func isNonescapable(_ result: Swift.String) -> Swift.Bool {
            let base = Planner.key(of: Rule.Counted.unqualified(result))
            let spans: Swift.Set<Swift.String> = ["Span", "RawSpan", "MutableSpan", "MutableRawSpan", "OutputSpan", "OutputRawSpan", "UTF8Span"]
            return spans.contains(base) || shapes[base]?.isNonescapable == true
        }

        func rewriting(_ declaration: Rule.Counted.Declaration, binding: Binding) -> (Swift.String) -> Swift.String {
            let (aliases, declared, sealed) = (types.aliases, declared, binding.sealed)
            return { type in
                let rewritten = Planner.rewrite(type, declaration: declaration, binding: sealed)
                return selecting(
                    binding.unsealed(
                        Planner.qualified(
                            enclosed(scoped(rewritten, from: declaration.owner), binding: sealed),
                            from: declaration.owner,
                            among: aliases,
                            declared: declared
                        )
                    )
                )
            }
        }

        func enclosed(_ type: Swift.String, binding: Binding) -> Swift.String {
            guard let owner = binding.owner, owner.contains("<") else { return type }
            let components = Planner.components(of: owner)
            return Planner.substitute(type, bases: true) { path in
                guard !path.hasPrefix("."), !path.contains("::"), let first = path.split(separator: ".").first else { return nil }
                for count in components.indices.reversed() where count > 0 {
                    let scope = components.prefix(count).joined(separator: ".")
                    guard declared.contains(Rule.Counted.plain("\(Planner.key(of: scope)).\(first)")) else { continue }
                    return scope.contains("<") ? "\(scope).\(path)" : nil
                }
                return nil
            }
        }

        func scoped(_ type: Swift.String, from scope: Swift.String?) -> Swift.String {
            guard Planner.isExistential(type) else { return type }
            return Planner.substitute(type, bases: true) { resolve(protocol: $0, from: scope) }
        }

        func opened(_ declaration: Rule.Counted.Declaration) -> Rule.Counted.Declaration {
            var generics = declaration.generics
            var requirements = declaration.requirements
            let parameters = declaration.parameters.map { parameter in
                let isOptional = parameter.type.hasPrefix("(some ") && parameter.type.hasSuffix(")?")
                guard !parameter.defaulted, isOptional || parameter.type.hasPrefix("some ") else { return parameter }
                let name = "Opaque\(generics.count + 1)"
                generics.append(name)
                let composition = isOptional ? parameter.type.dropFirst(6).dropLast(2) : parameter.type.dropFirst(5)
                requirements.append(.init(subject: name, protocols: Planner.constraints(composition)))
                return .init(label: parameter.label, type: isOptional ? "\(name)?" : name, defaulted: false, isInout: parameter.isInout)
            }
            guard generics.count > declaration.generics.count else { return declaration }
            return .init(
                kind: declaration.kind,
                owner: declaration.owner,
                name: declaration.name,
                parameters: parameters,
                result: declaration.result,
                isOfClass: declaration.isOfClass,
                stored: declaration.stored,
                throwing: declaration.throwing,
                failable: declaration.failable,
                generics: generics,
                requirements: requirements,
                isMutating: declaration.isMutating,
                isAsync: declaration.isAsync
            )
        }

        static func constraints(_ composition: Swift.Substring) -> [Swift.String] {
            split(Swift.String(composition), on: "&")
                .map(Rule.Counted.normalized)
                .filter { !$0.hasPrefix("~") }
        }

        static func isOpaque(_ type: Swift.String) -> Swift.Bool { uses("some", in: type) }

        static func isExistential(_ type: Swift.String) -> Swift.Bool { uses("any", in: type) }

        static func uses(_ keyword: Swift.String, in type: Swift.String) -> Swift.Bool {
            type.split { !($0.isLetter || $0.isNumber || $0 == "_" || $0 == "`" || $0 == " ") }
                .contains { $0.drop { $0 == " " }.hasPrefix("\(keyword) ") }
        }

        mutating func existential(written: Swift.String, depth: Swift.Int) -> Swift.String? {
            let normalized = Rule.Counted.normalized(written)
            guard !normalized.hasSuffix(".Type"), !boxing.contains(normalized) else { return nil }
            boxing.insert(normalized)
            defer { boxing.remove(normalized) }
            let requirements = resolved(.init(subject: "Value", protocols: Planner.constraints(written.dropFirst(4))), from: nil)
            var associated: [Swift.String: (protocols: Swift.Set<Swift.String>, same: Swift.String?)] = [:]
            for requirement in requirements.dropFirst() {
                associated[Swift.String(requirement.subject.dropFirst("Value.".count))] = ([], requirement.same)
            }
            let protocols = Swift.Set(requirements.first?.protocols ?? [])
            guard let (concrete, _) = choose(protocols: protocols, associated: associated, depth: 0),
                let name = value(of: concrete, depth: depth + 1)
            else { return nil }
            return made(normalized, type: written, expression: "Self.\(name)", uses: [name])
        }

        static func qualified(
            _ type: Swift.String,
            from scope: Swift.String?,
            among aliases: [Swift.String: (type: Swift.String, scope: Swift.String?)],
            declared: Swift.Set<Swift.String>
        ) -> Swift.String {
            guard let scope else { return type }
            var enclosing = Planner.components(of: scope).map { Planner.stripped($0).0 }
            var candidates: [(plain: Swift.String, written: Swift.String)] = []
            while !enclosing.isEmpty {
                let written = enclosing.joined(separator: ".")
                candidates.append((Rule.Counted.unqualified(written), written))
                enclosing.removeLast()
            }
            return substitute(type, bases: true) { path in
                guard !path.contains("::"), let first = path.split(separator: ".").first.map(Swift.String.init), first != "Swift" else { return nil }
                for candidate in candidates {
                    if aliases[Rule.Counted.plain("\(candidate.plain).\(first)")] != nil { return "\(candidate.plain).\(path)" }
                    if declared.contains(Rule.Counted.plain("\(candidate.plain).\(path)")), Planner.ambiguous(path, among: declared) {
                        return "\(candidate.written).\(path)"
                    }
                }
                return nil
            }
        }

        static func ambiguous(_ name: Swift.String, among declared: Swift.Set<Swift.String>) -> Swift.Bool {
            let plain = Rule.Counted.plain(name)
            return declared.contains(plain) || declared.count { $0.hasSuffix(".\(plain)") } > 1
        }

        mutating func standard(base: Swift.String, arguments: [Swift.String], written: Swift.String, depth: Swift.Int) -> Swift.String? {
            let normalized = Rule.Counted.normalized(written)
            var names: [Swift.String] = []
            for argument in arguments.prefix(base == "Result" ? 1 : arguments.count) {
                guard let name = value(of: argument, depth: depth + 1) else { return nil }
                names.append(name)
            }
            let expression: Swift.String
            switch base {
            case "Array", "ContiguousArray", "ArraySlice", "Set": expression = "[Self.\(names[0])]"
            case "Dictionary", "KeyValuePairs": expression = "[Self.\(names[0]): Self.\(names[1])]"
            case "Optional": expression = "Self.\(names[0])"
            case "Range": expression = "Self.\(names[0])..<Self.\(names[0])"
            case "ClosedRange": expression = "Self.\(names[0])...Self.\(names[0])"
            case "Result": expression = ".success(Self.\(names[0]))"
            default: return nil
            }
            let open = written.firstIndex(of: "<") ?? written.endIndex
            let types = names.map(typeOf) + arguments.dropFirst(names.count)
            return made(normalized, type: "\(written[..<open])<\(types.joined(separator: ", "))>", expression: expression, uses: names)
        }

        mutating func own(written type: Swift.String, depth: Swift.Int) -> Swift.String? {
            let normalized = Rule.Counted.normalized(type)
            guard building.insert(normalized).inserted else { return nil }
            defer { building.remove(normalized) }
            guard let full = Planner.selected(normalized) ? exact(Planner.key(of: normalized)) : own(Planner.key(of: normalized)) else { return nil }
            let raw = sources[full]?.first?.owner ?? full
            let written = Planner.key(of: normalized) == full ? type : raw + (type.firstIndex(of: "<").map { Swift.String(type[$0...]) } ?? "")
            let frame = frame(of: full)
            let parameters = frame.components.flatMap(\.parameters)
            let (_, arguments) = Planner.stripped(normalized)
            guard arguments.count == parameters.count else { return nil }
            var binding = Binding(owner: written)
            binding.chosen = parameters
            for (parameter, argument) in zip(parameters, arguments) {
                binding.types[parameter] = argument
                binding.associated[parameter] = conformance(of: argument)?.associated ?? [:]
            }
            let fitting = (sources[full] ?? []).filter { declaration in
                guard let owner = declaration.owner, types.canonical(Planner.key(of: owner)) == full, !declaration.isAsync,
                    !declaration.failable, declaration.unpacked || declaration.refusal == nil && declaration.generics.isEmpty,
                    !declaration.parameters.contains(where: { ["IntegerLiteralType", "FloatLiteralType"].contains($0.type) })
                else { return false }
                return Planner.fits(owner, parameters: parameters, binding: binding)
                    && holds(declaration.requirements.flatMap { resolved($0, from: full) }, binding: binding)
            }
            let usable = fitting.filter { !$0.throwing }
            let ordered =
                usable.filter { ($0.kind == .enumCase && $0.parameters.isEmpty) || ($0.kind == .staticProperty && $0.result.map { own(Planner.key(of: $0)) == full } == true) }
                + usable.filter { $0.kind == .enumCase && !$0.parameters.isEmpty }
                + usable.filter { $0.kind == .initializer }
                + usable.filter { $0.kind == .staticFunction && $0.result.map { own(Planner.key(of: $0)) == full } == true }
            let foreign = known.contains(full) || renamed.contains(full)
            let shared = inherited
            let preferred = ordered.partitioned { $0.kind != .enumCase || !$0.parameters.isEmpty || !shared.contains($0.name) }
            for declaration in preferred.partitioned(first: { !$0.isGated }).partitioned(first: { $0.condition == nil }) {
                let rewrite = rewriting(declaration, binding: binding)
                guard let (list, uses, _) = self.arguments(for: declaration.parameters, rewrite: rewrite, depth: depth + 1, avoiding: full) else { continue }
                let joined = list.joined(separator: ", ")
                let expression: Swift.String
                switch declaration.kind {
                case .enumCase: expression = declaration.parameters.isEmpty ? "\(written).\(declaration.name)" : "\(written).\(declaration.name)(\(joined))"
                case .staticProperty: expression = "\(written).\(declaration.name)"
                case .staticFunction: expression = "\(written).\(declaration.name)(\(joined))"
                default: expression = "\(written)(\(joined))"
                }
                if let module = declaration.module { imports.insert(module) }
                return made(normalized, type: written, expression: expression, uses: uses)
            }
            guard parameters.isEmpty, let literal = literal(of: full) else {
                return lent(of: full, as: normalized, written: written, depth: depth)
                    ?? forced(fitting.filter { $0.throwing && $0.kind == .initializer }, of: full, as: normalized, written: written, binding: binding, depth: depth)
            }
            if foreign, let module = types.modules[Rule.Counted.plain(raw)] { imports.insert(module) }
            return made(normalized, type: written, expression: literal, uses: [])
        }

        mutating func forced(
            _ initializers: [Rule.Counted.Declaration],
            of full: Swift.String,
            as normalized: Swift.String,
            written: Swift.String,
            binding: Binding,
            depth: Swift.Int
        ) -> Swift.String? {
            func maker(_ declaration: Rule.Counted.Declaration, length: Swift.Int?) -> Swift.String {
                "\(full) \(declaration.spelled) \(declaration.parameters.map(\.type).joined(separator: ", ")) \(length ?? 0)"
            }
            let ordered = initializers.partitioned(first: { $0.condition == nil })
            var untried = ([nil] + Rule.Counted.Standard.lengths)
                .flatMap { length in ordered.map { (declaration: $0, length: length) } }
                .filter { !spent.contains(maker($0.declaration, length: $0.length)) }[...]
            while let (declaration, length) = untried.popFirst() {
                guard let (list, uses, _) = attempt(declaration, length: length, of: full, binding: binding, depth: depth) else { continue }
                if let module = declaration.module { imports.insert(module) }
                let another = untried.contains { other in
                    let saved = (values, made)
                    defer { (values, made) = saved }
                    return attempt(other.declaration, length: other.length, of: full, binding: binding, depth: depth) != nil
                }
                return made(
                    normalized,
                    type: written,
                    expression: "try! \(written)(\(list.joined(separator: ", ")))",
                    uses: uses,
                    maker: another ? maker(declaration, length: length) : nil
                )
            }
            return nil
        }

        mutating func attempt(
            _ initializer: Rule.Counted.Declaration,
            length: Swift.Int?,
            of full: Swift.String,
            binding: Binding,
            depth: Swift.Int
        ) -> (arguments: [Swift.String], uses: [Swift.String], setup: [Swift.String])? {
            let rewrite = rewriting(initializer, binding: binding)
            if length != nil {
                let saved = (values, made)
                let lengthened = initializer.parameters.contains { parameter in
                    let type = rewrite(parameter.type)
                    guard Planner.isArray(type), case .name = sized(type, count: 1, depth: depth + 1) else { return false }
                    return true
                }
                (values, made) = saved
                guard lengthened else { return nil }
            }
            return arguments(for: initializer.parameters, rewrite: rewrite, depth: depth + 1, avoiding: full, length: length)
        }

        mutating func lent(of full: Swift.String, as normalized: Swift.String, written: Swift.String, depth: Swift.Int) -> Swift.String? {
            guard shapes[full]?.isHeldNowhere != true else { return nil }
            if makers == nil { makers = lenders }
            making.insert(full)
            defer { making.remove(full) }
            let wanted = Planner.stripped(Rule.Counted.unqualified(normalized)).1.map(Rule.Counted.normalized)
            let outer = Planner.components(of: written).dropLast().joined(separator: ".")
            for declaration in makers?[full] ?? [] {
                guard var owner = declaration.owner, let result = declaration.result else { continue }
                var binding = Binding(owner: owner)
                if isGeneric(owner) {
                    guard let bound = bound(outer, to: declaration) else { continue }
                    (owner, binding) = (outer, bound)
                } else {
                    guard Planner.stripped(Rule.Counted.unqualified(result)).1.map(Rule.Counted.normalized) == wanted else { continue }
                }
                var uses: [Swift.String] = []
                var base = owner
                if declaration.kind == .instanceProperty || declaration.kind == .instanceFunction {
                    guard !making.contains(types.canonical(Planner.key(of: owner))), let receiver = value(of: owner, depth: depth + 1) else { continue }
                    uses.append(receiver)
                    base = "Self.\(receiver)"
                }
                let rewrite = rewriting(declaration, binding: binding)
                guard let (list, others, _) = arguments(for: declaration.parameters, rewrite: rewrite, depth: depth + 1, avoiding: full) else { continue }
                uses += others
                var expression = "\(base).\(declaration.name)"
                if declaration.kind == .staticFunction || declaration.kind == .instanceFunction {
                    expression += "(\(list.joined(separator: ", ")))"
                }
                if let module = declaration.module { imports.insert(module) }
                return made(normalized, type: written, expression: expression, uses: uses)
            }
            return nil
        }

        func isGeneric(_ owner: Swift.String) -> Swift.Bool {
            !frame(of: owner).components.allSatisfy { $0.parameters.isEmpty && $0.given.isEmpty }
        }

        mutating func bound(_ outer: Swift.String, to declaration: Rule.Counted.Declaration) -> Binding? {
            guard let owner = declaration.owner, types.canonical(Planner.key(of: outer)) == types.canonical(Planner.key(of: owner)) else { return nil }
            let parameters = frame(of: owner).components.flatMap(\.parameters)
            let arguments = Planner.components(of: outer).flatMap { Planner.stripped($0).1 }
            guard arguments.count == parameters.count else { return nil }
            var binding = Binding(owner: outer)
            binding.chosen = parameters
            for (parameter, argument) in zip(parameters, arguments) {
                binding.types[parameter] = argument
                binding.associated[parameter] = conformance(of: argument)?.associated ?? [:]
            }
            guard Planner.fits(owner, parameters: parameters, binding: binding),
                holds(declaration.requirements.flatMap { resolved($0, from: owner) }, binding: binding)
            else { return nil }
            return binding
        }

        var inherited: Swift.Set<Swift.String> {
            Swift.Set(
                sources.filter { types.protocols[$0.key] != nil }.values.joined()
                    .filter { $0.kind == .staticProperty }.map(\.name)
            )
        }

        var lenders: [Swift.String: [Rule.Counted.Declaration]] {
            var found: [Swift.String: [Rule.Counted.Declaration]] = [:]
            for (owner, members) in sources.sorted(by: { $0.key < $1.key }) where !owner.isEmpty && types.protocols[owner] == nil {
                let generic = isGeneric(owner)
                for declaration in members {
                    guard [.staticProperty, .staticFunction, .instanceProperty, .instanceFunction].contains(declaration.kind),
                        let written = declaration.owner, let result = declaration.result,
                        !declaration.throwing, !declaration.isAsync, !declaration.isMutating, declaration.refusal == nil,
                        declaration.generics.isEmpty, let made = returned(result, within: written), made != owner,
                        generic
                            ? made.hasPrefix("\(owner).") && !made.dropFirst(owner.count + 1).contains(".") && !result.contains("<")
                            : frame(of: written).requirements.isEmpty
                    else { continue }
                    found[made, default: []].append(declaration)
                }
            }
            return found.mapValues { members in
                members.partitioned { $0.kind == .staticProperty || $0.kind == .staticFunction }.partitioned { $0.condition == nil }
            }
        }

        func returned(_ result: Swift.String, within scope: Swift.String) -> Swift.String? {
            let name = Planner.key(of: result)
            var path = Planner.components(of: Planner.key(of: scope))
            while true {
                if let found = exact((path + [name]).joined(separator: ".")) { return found }
                if path.isEmpty { return nil }
                path.removeLast()
            }
        }

        func stated(_ type: Swift.String) -> (type: Swift.String, expression: Swift.String)? {
            let plain = Rule.Counted.plain(type)
            if let found = given[plain] { return found }
            guard !Planner.selected(type) else { return nil }
            let ending = given.filter { $0.key.hasSuffix(".\(plain)") }
            return ending.count == 1 ? ending.first?.value : nil
        }

        func literal(of full: Swift.String) -> Swift.String? {
            var conformed: Swift.Set<Swift.String> = []
            for conformance in types.conformances {
                let key = types.canonical(Planner.key(of: conformance.type))
                let isOther = owners.contains(key) || known.contains(key)
                guard key == full || !isOther && full.hasSuffix(".\(key)") else { continue }
                for name in conformance.protocols {
                    if let own = resolve(protocol: name, from: conformance.scope) {
                        conformed.formUnion(lineage(own).map(Rule.Counted.normalized))
                    } else {
                        conformed.insert(Rule.Counted.normalized(name))
                    }
                }
            }
            return Rule.Counted.Standard.literal(conforming: conformed)
        }

        static func fits(_ owner: Swift.String, parameters: [Swift.String], binding: Binding) -> Swift.Bool {
            let (_, given) = Planner.stripped(Rule.Counted.unqualified(owner))
            guard !given.isEmpty, given.count == parameters.count else { return true }
            return zip(parameters, given).allSatisfy { parameter, argument in
                binding.types[parameter].map { Rule.Counted.normalized($0) == Rule.Counted.normalized(argument) } ?? false
            }
        }

        mutating func holds(_ requirements: [Rule.Counted.Requirement], binding: Binding) -> Swift.Bool {
            for requirement in requirements {
                let subject = Planner.subject(requirement.subject, parameters: Swift.Array(binding.types.keys), protocol: false)
                let parts = subject.split(separator: ".").map(Swift.String.init)
                guard let type = binding.types[parts[0]] else { continue }
                let concrete = parts.count == 1 ? type : binding.associated[parts[0]]?[parts[1]]
                guard let concrete else { return false }
                if let same = requirement.same, Rule.Counted.normalized(same) != Rule.Counted.normalized(concrete) { return false }
                if !requirement.protocols.isEmpty {
                    guard let candidate = conformance(of: concrete), Swift.Set(requirement.protocols).isSubset(of: candidate.protocols) else {
                        return false
                    }
                }
            }
            return true
        }

        func typeOf(_ name: Swift.String) -> Swift.String {
            values.first { $0.name == name }?.type ?? name
        }

        mutating func made(
            _ key: Swift.String,
            type written: Swift.String,
            expression: Swift.String,
            uses: [Swift.String],
            maker: Swift.String? = nil
        ) -> Swift.String {
            let name = "value\(values.count + 1)"
            values.append(.init(name: name, type: written, expression: expression, uses: uses, maker: maker))
            made[key] = name
            return name
        }
    }

    extension Planner {
        static func key(of type: Swift.String) -> Swift.String {
            stripped(Rule.Counted.unqualified(type)).0
        }

        static func stripped(_ type: Swift.String) -> (Swift.String, [Swift.String]) {
            var name = ""
            var arguments: [Swift.String] = []
            var depth = 0
            var current = ""
            for character in type {
                switch character {
                case "<":
                    if depth > 0 { current.append(character) }
                    depth += 1

                case ">":
                    depth -= 1
                    if depth == 0 {
                        arguments += split(current, on: ",")
                        current = ""
                    } else {
                        current.append(character)
                    }

                default:
                    if depth == 0 { name.append(character) } else { current.append(character) }
                }
            }
            return (name, arguments)
        }

        static func generic(_ type: Swift.String) -> (Swift.String, [Swift.String])? {
            guard type.hasSuffix(">"), let open = type.firstIndex(of: "<") else { return nil }
            var depth = 0
            for index in type[open...].indices {
                if type[index] == "<" { depth += 1 }
                if type[index] == ">" { depth -= 1 }
                if depth == 0, index != type.index(before: type.endIndex) { return nil }
            }
            let inner = Swift.String(type[type.index(after: open)..<type.index(before: type.endIndex)])
            return (Swift.String(type[..<open]), split(inner, on: ","))
        }

        static func components(of type: Swift.String) -> [Swift.String] {
            var parts: [Swift.String] = []
            var current = ""
            var depth = 0
            for character in type {
                if character == "<" { depth += 1 }
                if character == ">" { depth -= 1 }
                if character == ".", depth == 0 {
                    parts.append(current)
                    current = ""
                } else {
                    current.append(character)
                }
            }
            parts.append(current)
            return parts
        }

        static func split(_ text: Swift.String, on separator: Swift.Character) -> [Swift.String] {
            var parts: [Swift.String] = []
            var current = ""
            var depth = 0
            for character in text {
                if "<([".contains(character) { depth += 1 }
                if ">)]".contains(character) { depth -= 1 }
                if character == separator, depth == 0 {
                    parts.append(current.trimmed)
                    current = ""
                } else {
                    current.append(character)
                }
            }
            if !current.allSatisfy(\.isWhitespace) { parts.append(current.trimmed) }
            return parts
        }

        static func substitute(_ type: Swift.String, bases: Swift.Bool = false, _ replace: (Swift.String) -> Swift.String?) -> Swift.String {
            let characters = Swift.Array(type) + [" "]
            var result = ""
            var path = ""
            var index = 0
            while index < characters.count {
                let character = characters[index]
                let selector = character == ":" && index + 1 < characters.count && characters[index + 1] == ":" && !path.isEmpty
                if character.isLetter || character.isNumber || character == "_" || character == "`" || character == "." || selector {
                    path += selector ? "::" : Swift.String(character)
                    index += selector ? 2 : 1
                    continue
                }
                if !path.isEmpty {
                    result += character == "<" && !bases ? path : replace(path) ?? path
                    path = ""
                }
                result.append(character)
                index += 1
            }
            return Swift.String(result.dropLast())
        }
    }

    extension Swift.Array {
        fileprivate func partitioned(first: (Element) -> Swift.Bool) -> Self { filter(first) + filter { !first($0) } }
    }

    extension Swift.String {
        fileprivate var trimmed: Swift.String {
            Swift.String(self.drop { $0.isWhitespace }.reversed().drop { $0.isWhitespace }.reversed())
        }
    }

    extension Written {

        var key: Swift.String { (setup + [expression]).joined(separator: "\n") }
    }

    extension Planner {

        func entry(_ declaration: Rule.Counted.Declaration) -> Swift.String {
            names.name(of: declaration)
        }
    }

    private enum Sized {
        case not
        case name(Swift.String)
        case cannot(Swift.String)
    }

    extension Planner {
        static let counting: [Swift.String: Swift.String] = [
            "Int": "Int", "UInt": "UInt", "Int16": "Int16", "UInt16": "UInt16", "Int32": "Int32", "UInt32": "UInt32",
            "Int64": "Int64", "UInt64": "UInt64", "String": "String",
        ]

        fileprivate mutating func sized(_ type: Swift.String, count: Swift.Int, depth: Swift.Int) -> Sized {
            let written = type.trimmed
            let normalized = Rule.Counted.normalized(written)
            let key = "\(normalized)#\(count)"
            if let name = made[key] { return .name(name) }
            if normalized == "String" {
                return .name(made(key, type: written, expression: "Swift.String(repeating: \"a\", count: \(count))", uses: []))
            }
            if normalized == "Substring" {
                return .name(made(key, type: written, expression: "Swift.Substring(Swift.String(repeating: \"a\", count: \(count)))", uses: []))
            }
            var base = ""
            var arguments: [Swift.String] = []
            if normalized.hasPrefix("["), normalized.hasSuffix("]") {
                let parts = Planner.split(Swift.String(normalized.dropFirst().dropLast()), on: ":")
                base = parts.count == 2 ? "Dictionary" : "Array"
                arguments = parts
            } else if let (name, inner) = Planner.generic(normalized), ["Array", "ContiguousArray", "ArraySlice", "Set", "Dictionary"].contains(name) {
                base = name
                arguments = inner
            } else {
                return .not
            }
            switch base {
            case "Array", "ContiguousArray", "ArraySlice":
                guard arguments.count == 1, let element = value(of: arguments[0], depth: depth + 1) else {
                    return .cannot("its \(normalized) parameter has no sample value of its element type")
                }
                return .name(made(key, type: "\(base)<\(typeOf(element))>", expression: "Swift.\(base)(repeating: Self.\(element), count: \(count))", uses: [element]))

            case "Set":
                guard arguments.count == 1, let make = Planner.distinct(arguments[0]) else {
                    return .cannot("its \(normalized) parameter has no way to make \(count) distinct elements")
                }
                return .name(made(key, type: written, expression: "Swift.Set((0..<\(count)).map { \(make) })", uses: []))

            default:
                guard arguments.count == 2, let make = Planner.distinct(arguments[0]) else {
                    return .cannot("its \(normalized) parameter has no way to make \(count) distinct keys")
                }
                guard let item = value(of: arguments[1], depth: depth + 1) else {
                    return .cannot("its \(normalized) parameter has no sample value of its value type")
                }
                return .name(
                    made(
                        key,
                        type: "Dictionary<\(arguments[0]), \(typeOf(item))>",
                        expression: "Swift.Dictionary(uniqueKeysWithValues: (0..<\(count)).map { (\(make), Self.\(item)) })",
                        uses: [item]
                    )
                )
            }
        }

        static func isArray(_ type: Swift.String) -> Swift.Bool {
            let normalized = Rule.Counted.normalized(type.trimmed)
            if normalized.hasPrefix("["), normalized.hasSuffix("]") {
                return Planner.split(Swift.String(normalized.dropFirst().dropLast()), on: ":").count == 1
            }
            return Planner.generic(normalized).map { ["Array", "ContiguousArray", "ArraySlice"].contains($0.0) } == true
        }

        static func distinct(_ element: Swift.String) -> Swift.String? {
            let type = Rule.Counted.normalized(element.trimmed)
            guard let name = counting[type] else { return nil }
            return name == "String" ? "Swift.String($0)" : "Swift.\(name)(truncatingIfNeeded: $0)"
        }
    }
#endif
