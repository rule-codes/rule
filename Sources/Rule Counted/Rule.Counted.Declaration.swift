#if Command
    package import Rule

    extension Rule.Counted {
        package struct Declaration: Sendable, Hashable {
            package let kind: Kind
            package let owner: Swift.String?
            package let name: Swift.String
            package let parameters: [Parameter]
            package let result: Swift.String?
            package let isOfClass: Swift.Bool
            package let throwing: Swift.Bool
            package let failable: Swift.Bool
            package let stored: Swift.Bool
            package let generics: [Swift.String]
            package let requirements: [Requirement]
            package let refusal: Swift.String?
            package let isMutating: Swift.Bool
            package let isAsync: Swift.Bool
            package let unpacked: Swift.Bool
            package var condition: Swift.String?
            package var module: Swift.String?
            package var isGated = false

            package init(
                kind: Kind,
                owner: Swift.String?,
                name: Swift.String,
                parameters: [Parameter],
                result: Swift.String?,
                isOfClass: Swift.Bool = false,
                stored: Swift.Bool = false,
                throwing: Swift.Bool = false,
                failable: Swift.Bool = false,
                generics: [Swift.String] = [],
                requirements: [Requirement] = [],
                refusal: Swift.String? = nil,
                isMutating: Swift.Bool = false,
                isAsync: Swift.Bool = false,
                unpacked: Swift.Bool = false
            ) {
                self.kind = kind
                self.owner = owner
                self.name = name
                self.parameters = parameters
                self.result = result
                self.isOfClass = isOfClass
                self.stored = stored
                self.throwing = throwing
                self.failable = failable
                self.generics = generics
                self.requirements = requirements
                self.refusal = refusal
                self.isMutating = isMutating
                self.isAsync = isAsync
                self.unpacked = unpacked
            }
        }
    }

    extension Rule.Counted.Declaration {
        func taking(_ parameters: [Rule.Counted.Parameter]) -> Self {
            var copy = Self(
                kind: kind,
                owner: owner,
                name: name,
                parameters: parameters,
                result: result,
                isOfClass: isOfClass,
                stored: stored,
                throwing: throwing,
                failable: failable,
                generics: generics,
                requirements: requirements,
                refusal: refusal,
                isMutating: isMutating,
                isAsync: isAsync,
                unpacked: unpacked
            )
            copy.condition = condition
            copy.module = module
            copy.isGated = isGated
            return copy
        }

        package static func isPlatform(_ condition: Swift.String) -> Swift.Bool {
            isPlatform(condition, literals: false)
        }

        package static func holds(_ condition: Swift.String) -> Swift.Bool? {
            var rest = Swift.Substring(condition.filter { !$0.isWhitespace })

            func or() -> Swift.Bool? {
                var value = and()
                while rest.hasPrefix("||") {
                    rest = rest.dropFirst(2)
                    let next = and()
                    value = value == true || next == true ? true : value == false && next == false ? false : nil
                }
                return value
            }

            func and() -> Swift.Bool? {
                var value = unary()
                while rest.hasPrefix("&&") {
                    rest = rest.dropFirst(2)
                    let next = unary()
                    value = value == false || next == false ? false : value == true && next == true ? true : nil
                }
                return value
            }

            func unary() -> Swift.Bool? {
                if rest.first == "!" {
                    rest = rest.dropFirst()
                    return unary().map { !$0 }
                }
                if rest.first == "(" {
                    rest = rest.dropFirst()
                    let value = or()
                    rest = rest.dropFirst()
                    return value
                }
                let word = rest.prefix { $0.isLetter || $0.isNumber || $0 == "_" }
                rest = rest.dropFirst(word.count)
                if rest.first == "(" {
                    var depth = 0
                    repeat {
                        if rest.first == "(" { depth += 1 }
                        if rest.first == ")" { depth -= 1 }
                        rest = rest.dropFirst()
                    } while depth > 0 && !rest.isEmpty
                    return nil
                }
                return word == "true" ? true : word == "false" ? false : nil
            }

            return or()
        }

        package var isExcluded: Swift.Bool { condition.flatMap(Self.holds) == false }

        static func isPlatform(_ condition: Swift.String, literals: Swift.Bool, flags: Swift.Bool = false) -> Swift.Bool {
            var rest = Swift.Substring(condition)
            var tests = 0
            while let character = rest.first {
                if character.isWhitespace || "!&|()".contains(character) {
                    rest = rest.dropFirst()
                    continue
                }
                if literals, let literal = ["true", "false"].first(where: rest.hasPrefix),
                    !(rest.dropFirst(literal.count).first.map { $0.isLetter || $0.isNumber || $0 == "_" } ?? false)
                {
                    rest = rest.dropFirst(literal.count)
                    tests += 1
                    continue
                }
                guard let test = ["os(", "canImport(", "arch(", "targetEnvironment(", "hasFeature("].first(where: rest.hasPrefix) else {
                    let word = rest.prefix { $0.isLetter || $0.isNumber || $0 == "_" }
                    guard flags, !word.isEmpty, rest.dropFirst(word.count).first != "(" else { return false }
                    rest = rest.dropFirst(word.count)
                    tests += 1
                    continue
                }
                rest = rest.dropFirst(test.count)
                guard let close = rest.firstIndex(of: ")"), rest[..<close].allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" }) else {
                    return false
                }
                if test == "hasFeature(", rest[..<close] == "Embedded" { return false }
                rest = rest[rest.index(after: close)...]
                tests += 1
            }
            return tests > 0
        }

        package var spelled: Swift.String {
            let base = owner.map { "\($0)." } ?? ""
            switch kind {
            case .staticProperty, .instanceProperty:
                return base + name

            case .enumCase:
                guard !parameters.isEmpty else { return base + name }
                return base + name + "(" + parameters.map { "\($0.label ?? "_"):" }.joined() + ")"

            case .initializer, .staticFunction, .instanceFunction, .freeFunction:
                let labels = parameters.map { "\($0.label ?? "_"):" }.joined()
                return base + "\(kind == .initializer ? "init" : name)(\(labels))"

            case .instanceSubscript, .staticSubscript:
                return base + "subscript(" + parameters.map { "\($0.label ?? "_"):" }.joined() + ")"

            case .infixOperator, .prefixOperator, .postfixOperator:
                let fixity = kind == .prefixOperator ? "prefix " : kind == .postfixOperator ? "postfix " : ""
                return base + fixity + name + "(" + parameters.map { _ in "_:" }.joined() + ")"
            }
        }

        package var isLiteral: Swift.Bool {
            kind == .initializer && parameters.count == 1 && parameters[0].label?.hasSuffix("Literal") == true
        }

        package var signature: Swift.String {
            switch kind {
            case .staticProperty, .instanceProperty, .enumCase, .infixOperator, .prefixOperator, .postfixOperator:
                return spelled

            case .initializer, .staticFunction, .instanceFunction, .freeFunction, .instanceSubscript, .staticSubscript:
                let base = owner.map { "\($0)." } ?? ""
                let called = kind == .initializer ? "init" : kind == .instanceSubscript || kind == .staticSubscript ? "subscript" : name
                let typed = parameters.map { "\($0.label ?? "_"): \($0.isInout ? "inout " : "")\($0.type)" }
                return base + called + "(" + typed.joined(separator: ", ") + ")"
            }
        }

        package var constrained: Swift.String {
            let required = requirements.compactMap { requirement in
                if let same = requirement.same { return "\(requirement.subject) == \(same)" }
                guard !requirement.protocols.isEmpty else { return nil }
                return "\(requirement.subject): \(requirement.protocols.joined(separator: " & "))"
            }
            guard !required.isEmpty else { return signature }
            return signature + " where " + Swift.Set(required).sorted().joined(separator: ", ")
        }

        static func compared(_ text: Swift.String) -> Swift.String {
            Rule.Counted.unqualified(Swift.String(text.filter { $0 != "`" && !$0.isWhitespace }))
        }
    }
#endif
