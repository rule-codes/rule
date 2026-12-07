public import Rule_Model

extension Rule.Counted {
    /// The values and counted calls for a target's public declarations, and what it could not write. `shapes` are
    /// the generic types the target declares, so a member of one, or of an extension of one, gets concrete types.
    public static func plan(_ declarations: [Declaration], shapes: [Swift.String: Shape] = [:]) -> Plan {
        plan(declarations, types: .init(shapes: shapes))
    }

    /// The plan with the target's protocols and conformances known, so a generic parameter constrained to a
    /// protocol of the package's own is given a type that conforms.
    public static func plan(_ declarations: [Declaration], types: Types) -> Plan {
        var planner = Planner(declarations: declarations, types: types)
        return planner.plan()
    }

    /// The count a call is expected to make: one for each new string, collection or class instance it returns, the
    /// result its caller asked for, and none otherwise. A tuple returns each of its parts, and an optional or a
    /// `Result` what it holds on success.
    static func expected(_ declaration: Declaration) -> Swift.Int {
        expected(kind: declaration.kind, isOfClass: declaration.isOfClass, result: declaration.result)
    }

    static func expected(kind: Declaration.Kind, isOfClass: Swift.Bool, result: Swift.String?) -> Swift.Int {
        if kind == .initializer { return isOfClass ? 1 : 0 }
        guard let result = result.map(Self.normalized) else { return 0 }
        return made(result)
    }

    /// How many new strings and collections a value of `type`, as written, holds at its top.
    static func made(_ type: Swift.String) -> Swift.Int {
        let type = type.trimmingPrefix(while: \.isWhitespace)
        let trimmed = Swift.String(type.reversed().drop(while: \.isWhitespace).reversed())
        if trimmed == "String" || trimmed.hasPrefix("[") { return 1 }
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

    /// The parts of a list of types separated by commas outside brackets, or nil where a bracket closes that was
    /// not opened in it: `Int) -> (Int` is not a list.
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

    /// A tuple's part without its label: `name: Set<Int>` as `Set<Int>`.
    static func unlabeled(_ part: Swift.String) -> Swift.String {
        let label = part.trimmingPrefix(while: \.isWhitespace).prefix { $0.isLetter || $0.isNumber || $0 == "_" }
        let rest = part.trimmingPrefix(while: \.isWhitespace).dropFirst(label.count)
        guard !label.isEmpty, rest.first == ":" else { return part }
        return Swift.String(rest.dropFirst())
    }

    /// A type as written, without the `Swift.` or `Swift::` qualifier.
    static func normalized(_ type: Swift.String) -> Swift.String {
        type.replacing("Swift::", with: "").replacing("Swift.", with: "")
    }

    /// A type as written, without `Swift.` and without any module selector such as `Error::`.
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

/// Why a declaration's generic parameters cannot be given concrete types.
private struct Reason: Swift.Error {
    let text: Swift.String
}

/// The concrete types a declaration's generic parameters are given, and the owner it is called on.
private struct Binding {
    /// Each generic parameter in scope, the owner's and the declaration's, with its concrete type.
    var types: [Swift.String: Swift.String] = [:]
    /// The associated types of each parameter's concrete type.
    var associated: [Swift.String: [Swift.String: Swift.String]] = [:]
    /// The owner as the call writes it, with its generic arguments.
    var owner: Swift.String?
    /// Whether the owner is a protocol, whose extension's members are called on a concrete type.
    var isProtocol = false
    /// The protocol the owner is, when it is one.
    var protocolName: Swift.String?
}

/// A written call: its expression, the values it names, the count it expects, and its setup lines.
private struct Written {
    var expression: Swift.String
    var uses: [Swift.String]
    var expected: Swift.Int
    var setup: [Swift.String]

    /// What tells two calls apart: their setup and their expression.
    var key: Swift.String { (setup + [expression]).joined(separator: "\n") }
}

private struct Planner {
    let declarations: [Rule.Counted.Declaration]
    let shapes: [Swift.String: Rule.Counted.Shape]
    let types: Rule.Counted.Types
    /// Protocols no type given to a generic parameter may conform to, while a call is written again to tell it
    /// from another declaration's.
    var excluded: Swift.Set<Swift.String> = []
    var values: [Rule.Counted.Plan.Value] = []
    /// The value already made for each type, by its normalized spelling.
    var made: [Swift.String: Swift.String] = [:]
    /// The package's own types, every owner, by normalized name without generic arguments.
    let owners: Swift.Set<Swift.String>

    init(declarations: [Rule.Counted.Declaration], types: Rule.Counted.Types) {
        self.declarations = declarations
        self.shapes = types.shapes
        self.types = types
        self.owners = Swift.Set(declarations.compactMap { $0.owner.map { Planner.key(of: $0) } })
    }
}

extension Planner {

    mutating func plan() -> Rule.Counted.Plan {
        var calls: [Rule.Counted.Plan.Call] = []
        var refusals: [Rule.Counted.Refusal] = []
        /// Each expression written, with the declaration it was written for.
        var expressions: [Swift.String: Rule.Counted.Declaration] = [:]
        var tests: Swift.Set<Swift.String> = []
        for declaration in declarations where declaration.kind != .enumCase && !declaration.stored {
            if let reason = declaration.refusal {
                refusals.append(.init(declaration: declaration.spelled, reason: reason))
                continue
            }
            var outcome = call(for: declaration)
            if case .success(let written) = outcome, let other = expressions[written.key] {
                outcome = distinct(declaration, from: other)
                if case .success(let again) = outcome, expressions[again.key] != nil {
                    outcome = .failure(Planner.same(declaration, as: other))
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
                    + (expected == 0 ? " makes no allocation" : " makes at most one allocation")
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
                        declaration: declaration.spelled,
                        setup: written.setup
                    )
                )
            }
        }
        return .init(values: values, calls: calls, refusals: refusals)
    }

    /// A call for `declaration` that differs from the call of `other`, which has the same expression: in a
    /// protocol's extension, written again on a type that does not conform to `other`'s protocol, so the compiler
    /// picks this declaration. A declaration the type system tells apart from `other` only by a constraint no
    /// standard type separates (`~Escapable`) is listed.
    mutating func distinct(
        _ declaration: Rule.Counted.Declaration,
        from other: Rule.Counted.Declaration
    ) -> Swift.Result<Written, Rule.Counted.Refusal> {
        let refusal = Planner.same(declaration, as: other)
        guard let mine = declaration.owner.flatMap({ frame(of: $0).protocolName }),
            let theirs = other.owner.flatMap({ frame(of: $0).protocolName }), mine != theirs
        else { return .failure(refusal) }
        let saved = excluded
        excluded = [theirs]
        defer { excluded = saved }
        guard case .success(let written) = call(for: declaration) else { return .failure(refusal) }
        return .success(written)
    }

    /// The refusal of a declaration whose call is the same as `other`'s, which the detail names.
    static func same(_ declaration: Rule.Counted.Declaration, as other: Rule.Counted.Declaration) -> Rule.Counted.Refusal {
        .init(
            declaration: declaration.spelled,
            reason: "its call is the same as another declaration's, and no standard type tells them apart",
            detail: other.spelled
        )
    }

    mutating func call(for declaration: Rule.Counted.Declaration) -> Swift.Result<Written, Rule.Counted.Refusal> {
        let binding: Binding
        switch bind(declaration) {
        case .success(let bound): binding = bound
        case .failure(let reason): return .failure(.init(declaration: declaration.spelled, reason: reason.text))
        }
        let rewrite = { (type: Swift.String) in Planner.rewrite(type, declaration: declaration, binding: binding) }
        let isOperator = [.infixOperator, .prefixOperator, .postfixOperator].contains(declaration.kind)
        guard let made = arguments(for: declaration.parameters, rewrite: rewrite, depth: 0, avoiding: nil, labeled: !isOperator, call: true)
        else {
            let missing = declaration.parameters.first { !$0.defaulted && $0.closure == nil && value(probing: rewrite($0.type)) == nil }
            return .failure(.init(declaration: declaration.spelled, reason: "no value for a parameter of type \(missing.map { rewrite($0.type) } ?? "a closure's result")"))
        }
        let arguments = made.arguments
        let list = arguments.joined(separator: ", ")
        let owner = binding.owner ?? declaration.owner ?? ""
        let attempt = declaration.throwing ? "try? " : ""
        let result = declaration.kind == .initializer ? owner : declaration.result.map(rewrite)
        let expected = Rule.Counted.expected(kind: declaration.kind, isOfClass: declaration.isOfClass, result: result)
        var uses = made.uses
        var setup = made.setup
        var expression: Swift.String
        switch declaration.kind {
        case .initializer:
            expression = "\(attempt)\(owner)(\(list))"

        case .staticFunction:
            expression = "\(attempt)\(owner).\(declaration.name)(\(list))"

        case .staticProperty:
            expression = "\(owner).\(declaration.name)"

        case .freeFunction:
            expression = "\(attempt)\(declaration.name)(\(list))"

        case .instanceFunction, .instanceProperty, .instanceSubscript:
            guard let receiver = value(of: owner, depth: 0) else {
                return .failure(.init(declaration: declaration.spelled, reason: "no value of \(declaration.owner ?? owner) to call it on"))
            }
            var base = "Self.\(receiver)"
            if declaration.isMutating {
                setup.insert("var copy = Self.\(receiver)", at: 0)
                base = "copy"
            }
            switch declaration.kind {
            case .instanceFunction: expression = "\(attempt)\(base).\(declaration.name)(\(list))"
            case .instanceSubscript: expression = "\(base)[\(list)]"
            default: expression = "\(attempt)\(base).\(declaration.name)"
            }
            uses = [receiver] + uses

        case .staticSubscript:
            expression = "\(owner)[\(list)]"

        case .infixOperator:
            guard arguments.count == 2 else { return .failure(.init(declaration: declaration.spelled, reason: "an operator with defaulted operands")) }
            expression = "\(attempt)(\(arguments[0]) \(declaration.name) \(arguments[1]))"

        case .prefixOperator:
            guard arguments.count == 1 else { return .failure(.init(declaration: declaration.spelled, reason: "an operator with defaulted operands")) }
            expression = "\(attempt)(\(declaration.name)\(arguments[0]))"

        case .postfixOperator:
            guard arguments.count == 1 else { return .failure(.init(declaration: declaration.spelled, reason: "an operator with defaulted operands")) }
            expression = "\(attempt)(\(arguments[0])\(declaration.name))"

        case .enumCase, .macro:
            return .failure(.init(declaration: declaration.spelled, reason: declaration.kind == .macro ? "a macro" : "a case"))
        }
        if !declaration.generics.isEmpty, let result, result != "Void", result != "()" {
            expression = declaration.throwing ? "((\(expression)) as \(result)?)" : "(\(expression) as \(result))"
        }
        return .success(.init(expression: expression, uses: uses, expected: expected, setup: setup))
    }

    /// The arguments for `parameters`, each a value made outside the count or a closure that captures nothing;
    /// nil when one cannot be made. A parameter of the type `avoiding` is not made, so a value is not built from
    /// itself.
    /// In a counted call (`call`), an `inout` parameter is given a variable made in its test's setup; a value
    /// built for a `static let` cannot take one. An operator's operands have no labels.
    mutating func arguments(
        for parameters: [Rule.Counted.Parameter],
        rewrite: (Swift.String) -> Swift.String,
        depth: Swift.Int,
        avoiding: Swift.String?,
        labeled: Swift.Bool = true,
        call: Swift.Bool = false
    ) -> (arguments: [Swift.String], uses: [Swift.String], setup: [Swift.String])? {
        var uses: [Swift.String] = []
        var arguments: [Swift.String] = []
        var setup: [Swift.String] = []
        for parameter in parameters where !parameter.defaulted {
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
            if let avoiding, own(Planner.key(of: type)) == avoiding { return nil }
            guard let name = value(of: type, depth: depth) else { return nil }
            uses.append(name)
            if parameter.isInout {
                guard call else { return nil }
                let variable = "argument\(setup.count + 1)"
                setup.append("var \(variable) = Self.\(name)")
                arguments.append(labeled ? "\(label)&\(variable)" : variable)
                continue
            }
            arguments.append("\(label)Self.\(name)")
        }
        return (arguments, uses, setup)
    }

    /// Whether a value of `type` can be made, without keeping what was made.
    mutating func value(probing type: Swift.String) -> Swift.String? {
        let saved = (values, made)
        defer { (values, made) = saved }
        return value(of: type, depth: 0)
    }
}

extension Planner {
    /// The generic parameters of the owner, component by component, and what the owner's declaration requires of
    /// them; for a standard protocol, the one parameter `Self`.
    func frame(
        of owner: Swift.String
    ) -> (
        components: [(name: Swift.String, parameters: [Swift.String], given: [Swift.String])],
        requirements: [Rule.Counted.Requirement],
        protocolName: Swift.String?
    ) {
        let normalized = Rule.Counted.unqualified(owner)
        if Rule.Counted.Standard.protocols.contains(normalized), shapes[normalized] == nil {
            return (components: [], requirements: [.init(subject: "Self", protocols: [normalized])], protocolName: normalized)
        }
        if let own = resolve(protocol: owner, from: nil), types.protocols[own] != nil {
            return (components: [], requirements: [.init(subject: "Self", protocols: [own])], protocolName: own)
        }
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

    /// The concrete types of the declaration's generic parameters, or why none can be given.
    mutating func bind(_ declaration: Rule.Counted.Declaration) -> Swift.Result<Binding, Reason> {
        guard let owner = declaration.owner else {
            return solve(parameters: declaration.generics, requirements: declaration.requirements.map { resolved($0, from: nil) })
        }
        let frame = frame(of: owner)
        let ownerParameters = frame.protocolName == nil ? frame.components.flatMap(\.parameters) : ["Self"]
        let parameters = ownerParameters + declaration.generics
        let isProtocol = frame.protocolName != nil
        let requirements =
            frame.requirements.map { resolved($0, from: owner) }
            + declaration.requirements.map { requirement in
                Rule.Counted.Requirement(
                    subject: Planner.subject(requirement.subject, parameters: parameters, protocol: isProtocol),
                    protocols: resolved(requirement, from: owner).protocols,
                    same: requirement.same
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

    /// A requirement's subject as the solver reads it: `Self.Element` in a type's extension is `Element`, and an
    /// associated type named alone in a protocol's extension is `Self.Element`.
    static func subject(_ subject: Swift.String, parameters: [Swift.String], protocol isProtocol: Swift.Bool) -> Swift.String {
        let normalized = Rule.Counted.normalized(subject)
        if isProtocol {
            if normalized == "Self" || normalized.hasPrefix("Self.") { return normalized }
            let first = normalized.split(separator: ".").first.map(Swift.String.init) ?? normalized
            return parameters.contains(first) ? normalized : "Self.\(normalized)"
        }
        return normalized.hasPrefix("Self.") ? Swift.String(normalized.dropFirst(5)) : normalized
    }

    /// Gives each parameter a concrete type that meets what is required of it and of its associated types.
    mutating func solve(parameters: [Swift.String], requirements: [Rule.Counted.Requirement]) -> Swift.Result<Binding, Reason> {
        var binding = Binding()
        var pending = parameters
        for _ in 0...parameters.count {
            var waiting: [Swift.String] = []
            for parameter in pending {
                let own = requirements.filter { Rule.Counted.normalized($0.subject) == parameter }
                if let same = own.compactMap(\.same).first {
                    let first = Swift.String(same.split(separator: ".").first ?? "")
                    if parameters.contains(first), binding.types[first] == nil, first != parameter {
                        waiting.append(parameter)
                        continue
                    }
                    let concrete = Planner.substitute(same) { path in
                        let parts = path.split(separator: ".").map(Swift.String.init)
                        guard let type = binding.types[parts[0]] else { return nil }
                        return parts.count == 1 ? type : parts.count == 2 ? binding.associated[parts[0]]?[parts[1]] : nil
                    }
                    binding.types[parameter] = concrete
                    binding.associated[parameter] = Planner.candidate(spelled: concrete)?.associated ?? [:]
                    continue
                }
                let protocols = Swift.Set(own.flatMap(\.protocols))
                var associated: [Swift.String: (protocols: Swift.Set<Swift.String>, same: Swift.String?)] = [:]
                for requirement in requirements {
                    let subject = Rule.Counted.normalized(requirement.subject)
                    guard subject.hasPrefix("\(parameter).") else { continue }
                    let name = Swift.String(subject.dropFirst(parameter.count + 1))
                    var entry = associated[name] ?? ([], nil)
                    entry.protocols.formUnion(requirement.protocols)
                    if let same = requirement.same {
                        let first = Swift.String(same.split(separator: ".").first ?? "")
                        entry.same = binding.types[first].map { type in same.count == first.count ? type : same } ?? same
                    }
                    associated[name] = entry
                }
                guard let (concrete, types) = choose(protocols: protocols, associated: associated, depth: 0) else {
                    let named = protocols.sorted().joined(separator: " & ")
                    return .failure(Reason(text: named.isEmpty ? "no known type meets the requirements on \(parameter)'s associated types" : "no known type conforms to \(named)"))
                }
                binding.types[parameter] = concrete
                binding.associated[parameter] = types
            }
            if waiting.isEmpty { return .success(binding) }
            pending = waiting
        }
        return .failure(Reason(text: "generic parameters that are the same as each other in a loop"))
    }

    /// The first candidate that conforms to `protocols` and whose associated types meet `associated`, with its
    /// associated types.
    /// The standard candidates are tried first, then the types the package says conform to its own protocols,
    /// each only when a value of it can be made.
    mutating func choose(
        protocols: Swift.Set<Swift.String>,
        associated: [Swift.String: (protocols: Swift.Set<Swift.String>, same: Swift.String?)],
        depth: Swift.Int
    ) -> (Swift.String, [Swift.String: Swift.String])? {
        guard depth < 3 else { return nil }
        candidates: for candidate in Rule.Counted.Standard.candidates + conformers
        where protocols.isSubset(of: candidate.protocols) && candidate.protocols.isDisjoint(with: excluded) {
            if !Rule.Counted.Standard.candidates.contains(candidate), value(probing: candidate.spelled) == nil { continue }
            var element = "Int"
            if candidate.spelled.hasSuffix("<E>") {
                let wanted = associated["Element"]
                if let same = wanted?.same {
                    element = same
                } else if let wanted, !wanted.protocols.isEmpty {
                    guard let (chosen, _) = choose(protocols: wanted.protocols, associated: [:], depth: depth + 1) else { continue }
                    element = chosen
                }
            }
            let types = candidate.associated.mapValues { $0 == "E" ? element : $0.replacing("<E>", with: "<\(element)>") }
            for (name, wanted) in associated {
                guard let type = types[name] else { continue candidates }
                if let same = wanted.same, Rule.Counted.normalized(same) != type { continue candidates }
                if !wanted.protocols.isEmpty, !(Planner.candidate(spelled: type).map { wanted.protocols.isSubset(of: $0.protocols) } ?? false) {
                    continue candidates
                }
            }
            return (candidate.spelled.replacing("<E>", with: "<\(element)>"), types)
        }
        return nil
    }

    /// The candidate a concrete type is, `Array<X>` and `Set<X>` included.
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

    /// A protocol's full name in the package, looked up from `scope` outward, when the package declares it.
    func resolve(protocol name: Swift.String, from scope: Swift.String?) -> Swift.String? {
        let plain = Rule.Counted.plain(name)
        var path = scope.map { Planner.key(of: Rule.Counted.plain($0)).split(separator: ".").map(Swift.String.init) } ?? []
        while true {
            let full = (path + [plain]).joined(separator: ".")
            if types.protocols[full] != nil { return full }
            if let alias = types.aliases[full], Rule.Counted.plain(alias.type) != full {
                return resolve(protocol: alias.type, from: alias.scope)
            }
            if path.isEmpty { return nil }
            path.removeLast()
        }
    }

    /// A requirement with each protocol of the package's own named in full.
    func resolved(_ requirement: Rule.Counted.Requirement, from scope: Swift.String?) -> Rule.Counted.Requirement {
        .init(
            subject: requirement.subject,
            protocols: requirement.protocols.map { resolve(protocol: $0, from: scope) ?? $0 },
            same: requirement.same
        )
    }

    /// The package's own protocols a protocol inherits, itself included, by full name.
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

    /// The types the package says conform to its own protocols, as candidates: each with every generic
    /// parameter given by the conformance's same-type requirements, with the protocols it conforms to.
    var conformers: [Rule.Counted.Standard.Candidate] {
        var protocols: [Swift.String: Swift.Set<Swift.String>] = [:]
        // A generic conformer's parameters stand for the associated types of the same name
        // (`Witness<Element, Failure>` for `Protocol<Element, Failure>`).
        var associated: [Swift.String: [Swift.String: Swift.String]] = [:]
        var order: [Swift.String] = []
        for conformance in types.conformances {
            let base = Planner.key(of: conformance.type)
            let parameters = shapes[base]?.parameters ?? Rule.Counted.Standard.generics[base]?.parameters ?? []
            // Each generic parameter is given the type a same-type requirement names, or else the first standard
            // candidate that meets what the type and the conformance require of it.
            let required = (shapes[base]?.requirements ?? Rule.Counted.Standard.generics[base]?.requirements ?? []) + conformance.requirements
            var arguments: [Swift.String] = []
            for parameter in parameters {
                let own = required.filter { Rule.Counted.normalized($0.subject) == parameter }
                if let same = own.compactMap(\.same).first {
                    arguments.append(Rule.Counted.normalized(same))
                    continue
                }
                let wanted = Swift.Set(own.flatMap(\.protocols).map(Rule.Counted.normalized))
                guard let chosen = Rule.Counted.Standard.candidates.first(where: { !$0.spelled.contains("<") && wanted.isSubset(of: $0.protocols) })
                else { break }
                arguments.append(chosen.spelled)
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
            if let standard = Planner.candidate(spelled: spelled) { conformed.formUnion(standard.protocols) }
            if base == "Optional", let wrapped = arguments.first, let standard = Planner.candidate(spelled: wrapped) {
                conformed.formUnion(standard.protocols.intersection(Rule.Counted.Standard.common))
            }
            if protocols[spelled] == nil { order.append(spelled) }
            associated[spelled, default: [:]].merge(zip(parameters, arguments)) { first, _ in first }
            protocols[spelled, default: []].formUnion(conformed)
        }
        return order.compactMap { spelled in
            guard let conformed = protocols[spelled], conformed.contains(where: { types.protocols[$0] != nil }) else { return nil }
            return .init(spelled: spelled, protocols: conformed, associated: associated[spelled] ?? [:])
        }
    }

    /// A declaration's type with its generic parameters, their associated types and its owner written concretely.
    static func rewrite(_ type: Swift.String, declaration: Rule.Counted.Declaration, binding: Binding) -> Swift.String {
        let owner = declaration.owner.map(Rule.Counted.unqualified)
        return substitute(type) { path in
            // A metatype, `T.Type`, is the metatype of what `T` is given.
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
                if parts.count == 2 { return binding.associated[parts[0]]?[parts[1]] }
                return nil
            }
            if binding.isProtocol, parts.count == 1 { return binding.associated["Self"]?[parts[0]] }
            return nil
        }
    }
}

extension Planner {
    /// The full name of the package's own type a type as written names: itself, or the one owner it ends.
    func own(_ key: Swift.String) -> Swift.String? {
        if owners.contains(key) { return key }
        let ending = owners.filter { $0.hasSuffix(".\(key)") }
        return ending.count == 1 ? ending.first : nil
    }

    /// The name of a value of `type`, made when it is first needed; nil when none can be made.
    mutating func value(of type: Swift.String, depth: Swift.Int) -> Swift.String? {
        let written = type.trimmed
        let normalized = Rule.Counted.normalized(written)
        if let name = made[normalized] { return name }
        guard depth < 4 else { return nil }
        if normalized.hasSuffix("?") {
            guard let wrapped = value(of: Swift.String(written.dropLast()), depth: depth) else { return nil }
            return made(normalized, type: "\(typeOf(wrapped))?", expression: "Self.\(wrapped)", uses: [wrapped])
        }
        if normalized.hasSuffix(".Type") {
            return made(normalized, type: written, expression: "\(written.dropLast(5)).self", uses: [])
        }
        if let literal = Rule.Counted.Standard.literals[normalized] {
            return made(normalized, type: written, expression: literal, uses: [])
        }
        if normalized.hasPrefix("("), normalized.hasSuffix(")"), !normalized.contains("->") {
            // A tuple, its elements labelled or not: `(Int, Int)`, `(first: Int, second: String)`.
            let parts = Planner.split(Swift.String(written.dropFirst().dropLast()), on: ",")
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
        return own(written: written, depth: depth)
    }

    /// A value of a standard generic type, made from values of its arguments.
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
        case "Dictionary": expression = "[Self.\(names[0]): Self.\(names[1])]"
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

    /// A value of one of the package's own types, from a case, a static property or a public initializer whose
    /// arguments can be made, with the type's generic arguments written in.
    mutating func own(written type: Swift.String, depth: Swift.Int) -> Swift.String? {
        let normalized = Rule.Counted.normalized(type)
        guard let full = own(Planner.key(of: normalized)) else { return nil }
        let raw = declarations.first { $0.owner.map(Planner.key(of:)) == full }?.owner ?? full
        let written = Planner.key(of: normalized) == full ? type : raw + (type.firstIndex(of: "<").map { Swift.String(type[$0...]) } ?? "")
        let frame = frame(of: full)
        let parameters = frame.components.flatMap(\.parameters)
        let (_, arguments) = Planner.stripped(normalized)
        guard arguments.count == parameters.count else { return nil }
        var binding = Binding(owner: written)
        for (parameter, argument) in zip(parameters, arguments) {
            binding.types[parameter] = argument
            binding.associated[parameter] = Planner.candidate(spelled: argument)?.associated ?? [:]
        }
        let usable = declarations.filter { declaration in
            guard let owner = declaration.owner, Planner.key(of: owner) == full, declaration.refusal == nil, !declaration.throwing,
                !declaration.failable, declaration.generics.isEmpty
            else { return false }
            return Planner.holds(declaration.requirements, binding: binding)
        }
        let ordered =
            usable.filter { ($0.kind == .enumCase && $0.parameters.isEmpty) || ($0.kind == .staticProperty && $0.result.map { own(Planner.key(of: $0)) == full } == true) }
            + usable.filter { $0.kind == .enumCase && !$0.parameters.isEmpty }
            + usable.filter { $0.kind == .initializer }
        for declaration in ordered {
            let rewrite = { (type: Swift.String) in Planner.rewrite(type, declaration: declaration, binding: binding) }
            guard let (list, uses, _) = self.arguments(for: declaration.parameters, rewrite: rewrite, depth: depth + 1, avoiding: full) else { continue }
            let joined = list.joined(separator: ", ")
            let expression: Swift.String
            switch declaration.kind {
            case .enumCase: expression = declaration.parameters.isEmpty ? "\(written).\(declaration.name)" : "\(written).\(declaration.name)(\(joined))"
            case .staticProperty: expression = "\(written).\(declaration.name)"
            default: expression = "\(written)(\(joined))"
            }
            return made(normalized, type: written, expression: expression, uses: uses)
        }
        return nil
    }

    /// Whether what a declaration's extension requires of the owner's parameters holds for the arguments given.
    static func holds(_ requirements: [Rule.Counted.Requirement], binding: Binding) -> Swift.Bool {
        for requirement in requirements {
            let subject = Planner.subject(requirement.subject, parameters: Swift.Array(binding.types.keys), protocol: false)
            let parts = subject.split(separator: ".").map(Swift.String.init)
            guard let type = binding.types[parts[0]] else { continue }
            let concrete = parts.count == 1 ? type : binding.associated[parts[0]]?[parts[1]]
            guard let concrete else { return false }
            if let same = requirement.same, Rule.Counted.normalized(same) != Rule.Counted.normalized(concrete) { return false }
            if !requirement.protocols.isEmpty {
                guard let candidate = Planner.candidate(spelled: concrete), Swift.Set(requirement.protocols).isSubset(of: candidate.protocols) else {
                    return false
                }
            }
        }
        return true
    }

    /// The type a made value is written with.
    func typeOf(_ name: Swift.String) -> Swift.String {
        values.first { $0.name == name }?.type ?? name
    }

    mutating func made(_ key: Swift.String, type written: Swift.String, expression: Swift.String, uses: [Swift.String]) -> Swift.String {
        let name = "value\(values.count + 1)"
        values.append(.init(name: name, type: written, expression: expression, uses: uses))
        made[key] = name
        return name
    }
}

extension Planner {
    /// A type's normalized name without any generic arguments: `Swift.Array<Int>.Builder` is `Array.Builder`.
    static func key(of type: Swift.String) -> Swift.String {
        stripped(Rule.Counted.unqualified(type)).0
    }

    /// A type without its generic argument lists, and the arguments of all of them, in order.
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

    /// `Base<A, B>`, when the type is one name followed by its one argument list.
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

    /// The components of a dotted type, each with its own argument list.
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

    /// The parts of `text` between top-level separators, trimmed.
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

    /// The type with each dotted name replaced where `replace` gives a replacement; a name followed by its own
    /// generic arguments is kept.
    static func substitute(_ type: Swift.String, _ replace: (Swift.String) -> Swift.String?) -> Swift.String {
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
                result += character == "<" ? path : replace(path) ?? path
                path = ""
            }
            result.append(character)
            index += 1
        }
        return Swift.String(result.dropLast())
    }
}

extension Swift.String {
    fileprivate var trimmed: Swift.String {
        Swift.String(self.drop { $0.isWhitespace }.reversed().drop { $0.isWhitespace }.reversed())
    }
}
