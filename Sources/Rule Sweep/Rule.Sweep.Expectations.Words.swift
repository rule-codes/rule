#if Command
    import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Sweep.Expectations {
        struct Words {
            var values: [Swift.String: [Word]] = [:]
            var isShort = false
        }
    }

    extension Rule.Sweep.Expectations.Words {
        typealias Word = Rule.Sweep.Expectations.Word

        static let longest = 200

        static func plain(_ text: Swift.String) -> Swift.String { text.filter { $0 != "`" && $0 != "$" } }

        static func isType(_ name: Swift.String) -> Swift.Bool { name.first.map { $0.isUppercase || $0.isNumber } ?? false }

        static func isPath(_ expression: ExprSyntax) -> Swift.Bool {
            if let reference = expression.as(DeclReferenceExprSyntax.self) { return isType(plain(reference.baseName.text)) }
            guard let access = expression.as(MemberAccessExprSyntax.self), let base = access.base else { return false }
            return isType(plain(access.declName.baseName.text)) && isPath(base)
        }

        static func number(_ text: Swift.String) -> Swift.String {
            let digits = text.filter { $0 != "_" }.lowercased()
            for (prefix, radix) in [("0x", 16), ("0b", 2), ("0o", 8)] where digits.hasPrefix(prefix) {
                return Swift.UInt64(digits.dropFirst(2), radix: radix).map(Swift.String.init) ?? digits
            }
            return digits.hasSuffix(".0") ? Swift.String(digits.dropLast(2)) : digits
        }

        func callAsFunction(_ node: some SyntaxProtocol) -> [Word] {
            var words: [Word] = []
            append(Syntax(node), to: &words)
            return words
        }

        private func append(_ node: Syntax, to words: inout [Word]) {
            if let token = node.as(TokenSyntax.self) {
                append(token, to: &words)
            } else if let negative = node.as(PrefixOperatorExprSyntax.self), negative.operator.text == "-",
                case .literal(let text) = self(negative.expression).first, self(negative.expression).count == 1
            {
                words.append(.literal("-" + text))
            } else if let literal = node.as(StringLiteralExprSyntax.self), let value = literal.representedLiteralValue {
                words.append(.literal("\"" + value))
            } else if let macro = node.as(MacroExpansionExprSyntax.self), macro.macroName.text == "require", let first = macro.arguments.first {
                append(Syntax(first.expression), to: &words)
            } else if let access = node.as(MemberAccessExprSyntax.self) {
                let name = Self.plain(access.declName.baseName.text)
                if let base = access.base, !isShort || !Self.isType(name) || !Self.isPath(base) {
                    append(Syntax(base), to: &words)
                    words.append(.mark("."))
                } else if access.base == nil {
                    words.append(.mark("."))
                }
                words.append(.name(name))
                if let names = access.declName.argumentNames { append(Syntax(names), to: &words) }
            } else if let reference = node.as(DeclReferenceExprSyntax.self), let value = values[Self.plain(reference.baseName.text)] {
                words += value
            } else {
                for child in node.children(viewMode: .sourceAccurate) { append(child, to: &words) }
            }
        }

        private func append(_ token: TokenSyntax, to words: inout [Word]) {
            switch token.tokenKind {
            case .integerLiteral(let text): words.append(.literal(Self.number(text)))
            case .floatLiteral(let text): words.append(.literal(Self.number(text)))
            case .stringSegment(let text): words.append(.literal("\"" + text))
            case .keyword(.true), .keyword(.false), .keyword(.nil): words.append(.literal(token.text))
            case .keyword(.try), .keyword(.await), .keyword(.unsafe), .endOfFile, .semicolon: break
            case .binaryOperator(let text), .prefixOperator(let text), .postfixOperator(let text): words.append(.name(text))
            case .identifier(let text): words.append(.name(Self.plain(text)))
            case .comma where [.rightParen, .rightSquare].contains(token.nextToken(viewMode: .sourceAccurate)?.tokenKind): break

            default:
                if !token.text.isEmpty { words.append(.mark(token.text)) }
            }
        }
    }
#endif
