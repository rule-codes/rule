public import Rule_Model

extension Rule.Counted {
    /// The literal each standard type a parameter can take is written with.
    static let literals: [Swift.String: Swift.String] = [
        "Int": "1", "Int8": "1", "Int16": "1", "Int32": "1", "Int64": "1",
        "UInt": "1", "UInt8": "1", "UInt16": "1", "UInt32": "1", "UInt64": "1",
        "Double": "1.5", "Float": "1.5", "Bool": "true",
        "String": "\"a\"", "Character": "\"a\"", "StaticString": "\"a\"",
        "[UInt8]": "[1, 2, 3]", "[Int]": "[1, 2, 3]", "[String]": "[\"a\", \"b\"]",
    ]

    /// The values and counted calls for a target's public declarations, and what it could not write.
    public static func plan(_ declarations: [Declaration]) -> Plan {
        var planner = Planner(declarations: declarations)
        return planner.plan()
    }

    /// The count a call is expected to make: one when it returns a new string, collection or class instance, the
    /// result its caller asked for, and none otherwise.
    static func expected(_ declaration: Declaration) -> Swift.Int {
        if declaration.kind == .initializer { return declaration.isOfClass ? 1 : 0 }
        guard let result = declaration.result.map(Self.normalized) else { return 0 }
        if result == "String" || result.hasPrefix("[") { return 1 }
        for prefix in ["Array<", "ContiguousArray<", "Set<", "Dictionary<"] where result.hasPrefix(prefix) { return 1 }
        return 0
    }

    /// A type as written, without the `Swift.` qualifier.
    static func normalized(_ type: Swift.String) -> Swift.String {
        type.replacing("Swift.", with: "")
    }
}

private struct Planner {
    let declarations: [Rule.Counted.Declaration]
    var values: [Rule.Counted.Plan.Value] = []
    /// The value already made for each type, by its full name.
    var made: [Swift.String: Swift.String] = [:]
    /// The full names of the package's own types: every owner.
    let owners: Swift.Set<Swift.String>

    init(declarations: [Rule.Counted.Declaration]) {
        self.declarations = declarations
        self.owners = Swift.Set(declarations.compactMap(\.owner))
    }
}

extension Planner {

    mutating func plan() -> Rule.Counted.Plan {
        var calls: [Rule.Counted.Plan.Call] = []
        var refusals: [Rule.Counted.Refusal] = []
        var expressions: Swift.Set<Swift.String> = []
        var tests: Swift.Set<Swift.String> = []
        for declaration in declarations where declaration.kind != .enumCase && !declaration.stored {
            if let reason = declaration.refusal {
                refusals.append(.init(declaration: declaration.spelled, reason: reason))
                continue
            }
            switch call(for: declaration) {
            case .failure(let refusal):
                refusals.append(refusal)

            case .success(let (expression, uses)):
                guard expressions.insert(expression).inserted else { continue }
                let expected = Rule.Counted.expected(declaration)
                let base =
                    declaration.spelled.replacing("`", with: "")
                    + (expected == 0 ? " makes no allocation" : " makes at most one allocation")
                var test = base
                var index = 2
                while !tests.insert(test).inserted {
                    test = "\(base) \(index)"
                    index += 1
                }
                calls.append(.init(test: test, expression: expression, expected: expected, uses: uses, declaration: declaration.spelled))
            }
        }
        return .init(values: values, calls: calls, refusals: refusals)
    }

    mutating func call(for declaration: Rule.Counted.Declaration) -> Swift.Result<(Swift.String, [Swift.String]), Rule.Counted.Refusal> {
        var uses: [Swift.String] = []
        var arguments: [Swift.String] = []
        for parameter in declaration.parameters where !parameter.defaulted {
            guard let name = value(of: parameter.type, depth: 0) else {
                return .failure(.init(declaration: declaration.spelled, reason: "no value for a parameter of type \(parameter.type)"))
            }
            uses.append(name)
            arguments.append((parameter.label.map { "\($0): " } ?? "") + "Self.\(name)")
        }
        let list = arguments.joined(separator: ", ")
        let owner = declaration.owner ?? ""
        let attempt = declaration.throwing ? "try? " : ""
        switch declaration.kind {
        case .initializer:
            return .success(("\(attempt)\(owner)(\(list))", uses))

        case .staticFunction:
            return .success(("\(attempt)\(owner).\(declaration.name)(\(list))", uses))

        case .staticProperty:
            return .success(("\(owner).\(declaration.name)", uses))

        case .freeFunction:
            return .success(("\(attempt)\(declaration.name)(\(list))", uses))

        case .instanceFunction, .instanceProperty:
            guard let receiver = value(of: owner, depth: 0) else {
                return .failure(.init(declaration: declaration.spelled, reason: "no value of \(owner) to call it on"))
            }
            let member = declaration.kind == .instanceFunction ? "\(declaration.name)(\(list))" : declaration.name
            return .success(("\(attempt)Self.\(receiver).\(member)", [receiver] + uses))

        case .enumCase:
            return .failure(.init(declaration: declaration.spelled, reason: "a case"))
        }
    }

    /// The full name of the package's own type a type as written names: itself, or the one owner it ends.
    func own(_ type: Swift.String) -> Swift.String? {
        if owners.contains(type) { return type }
        let ending = owners.filter { $0.hasSuffix(".\(type)") }
        return ending.count == 1 ? ending.first : nil
    }

    /// The name of a value of `type`, made when it is first needed; nil when none can be made.
    mutating func value(of type: Swift.String, depth: Swift.Int) -> Swift.String? {
        let normalized = Rule.Counted.normalized(type)
        if normalized.hasSuffix("?") {
            guard let wrapped = value(of: Swift.String(normalized.dropLast()), depth: depth) else { return nil }
            return add(type: normalized, expression: "Self.\(wrapped)", uses: [wrapped])
        }
        if normalized.hasPrefix("["), normalized.hasSuffix("]"), !normalized.contains(":"), Rule.Counted.literals[normalized] == nil {
            guard let element = value(of: Swift.String(normalized.dropFirst().dropLast()), depth: depth) else { return nil }
            if let name = made[normalized] { return name }
            let type = values.first { $0.name == element }?.type ?? normalized
            return made(normalized, type: "[\(type)]", expression: "[Self.\(element)]", uses: [element])
        }
        if let literal = Rule.Counted.literals[normalized] {
            if let name = made[normalized] { return name }
            let name = add(type: normalized, expression: literal, uses: [])
            made[normalized] = name
            return name
        }
        guard depth < 3, let full = own(type) else { return nil }
        if let name = made[full] { return name }
        let usable = declarations.filter { $0.owner == full && $0.refusal == nil && !$0.throwing && !$0.failable }
        for declaration in usable {
            guard declaration.result.map({ own($0) == full }) ?? false else { continue }
            switch declaration.kind {
            case .enumCase:
                return made(full, expression: "\(full).\(declaration.name)", uses: [])

            case .staticProperty:
                return made(full, expression: "\(full).\(declaration.name)", uses: [])

            default:
                continue
            }
        }
        for declaration in usable where declaration.kind == .initializer {
            var uses: [Swift.String] = []
            var arguments: [Swift.String] = []
            var complete = true
            for parameter in declaration.parameters where !parameter.defaulted {
                guard own(parameter.type) != full, let name = value(of: parameter.type, depth: depth + 1) else {
                    complete = false
                    break
                }
                uses.append(name)
                arguments.append((parameter.label.map { "\($0): " } ?? "") + "Self.\(name)")
            }
            guard complete else { continue }
            return made(full, expression: "\(full)(\(arguments.joined(separator: ", ")))", uses: uses)
        }
        return nil
    }

    mutating func made(_ type: Swift.String, type written: Swift.String? = nil, expression: Swift.String, uses: [Swift.String]) -> Swift.String {
        let name = add(type: written ?? type, expression: expression, uses: uses)
        made[type] = name
        return name
    }

    mutating func add(type: Swift.String, expression: Swift.String, uses: [Swift.String]) -> Swift.String {
        let name = "value\(values.count + 1)"
        values.append(.init(name: name, type: type, expression: expression, uses: uses))
        return name
    }
}
