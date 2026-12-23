#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftParser
    internal import SwiftSyntax

    internal final class NamingMacroExpansionShortNameFinder {
        var matches: [(literal: StringLiteralExprSyntax, name: Swift::String)] = []

        init(viewMode _: SyntaxTreeViewMode) {}
    }

    private func namingMacroExpansionShortNameIsMessage(_ node: StringLiteralExprSyntax) -> Swift::Bool {
        var current = Syntax(node).parent
        while let candidate = current, !candidate.is(CodeBlockItemSyntax.self) {
            if candidate.is(ThrowStmtSyntax.self) { return true }
            if let argument = candidate.as(LabeledExprSyntax.self), argument.label?.text == "message" { return true }
            if let call = candidate.as(FunctionCallExprSyntax.self) {
                let callee =
                    call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text
                    ?? call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
                    ?? ""
                if ["Message", "Diagnostic", "Error"].contains(where: { callee.hasSuffix($0) }) { return true }
            }
            current = candidate.parent
        }
        return false
    }

    private func namingMacroExpansionShortNameGeneratedSource(
        _ node: StringLiteralExprSyntax
    ) -> Swift::String {
        var source = ""
        for segment in node.segments {
            switch segment {
            case .stringSegment(let text):
                source += namingMacroExpansionShortNameUnescaped(
                    text.content.text,
                    delimiter: node.openingPounds?.text ?? ""
                )

            case .expressionSegment:
                if !source.hasSuffix("__macro_interpolation__") { source += "__macro_interpolation__" }
            }
        }
        return source
    }

    private func namingMacroExpansionShortNameUnescaped(
        _ text: Swift::String,
        delimiter: Swift::String
    ) -> Swift::String {
        let escape = "\\" + delimiter
        guard text.contains(escape) else { return text }
        var result = ""
        var rest = Swift::Substring(text)
        while let range = rest.firstRange(of: escape) {
            result += rest[..<range.lowerBound]
            rest = rest[range.upperBound...]
            guard let next = rest.first else {
                result += escape
                break
            }
            rest = rest.dropFirst()
            switch next {
            case "n": result += "\n"
            case "t": result += "\t"
            case "r": result += "\r"
            case "0": result += "\0"
            case "\\", "\"", "'": result.append(next)

            case "u":
                guard rest.first == "{", let close = rest.firstIndex(of: "}"),
                    let value = Swift::UInt32(rest[rest.index(after: rest.startIndex)..<close], radix: 16),
                    let scalar = Swift::Unicode.Scalar(value)
                else {
                    result += escape + "u"
                    continue
                }
                result.unicodeScalars.append(scalar)
                rest = rest[rest.index(after: close)...]

            default:
                result += " "
            }
        }
        result += rest
        return result
    }

    private func namingMacroExpansionShortNameAliases(in source: Swift::String) -> [Swift::String] {
        source.matches(of: /typealias\s+(\w+)\s*=/).map { Swift::String($0.output.1) }
    }

    extension NamingMacroExpansionShortNameFinder {

        func walk(_ root: some SyntaxProtocol) {
            var generated: [(literal: StringLiteralExprSyntax, source: Swift::String)] = []
            Lint.Syntax.walk(in: root) { node in
                if node.is(FunctionDeclSyntax.self) { return .skipChildren }
                guard let literal = node.as(StringLiteralExprSyntax.self) else { return .visitChildren }
                if namingMacroExpansionShortNameIsMessage(literal) { return .skipChildren }
                generated.append((literal, namingMacroExpansionShortNameGeneratedSource(literal)))
                return .skipChildren
            }
            let declared = Swift::Set(generated.flatMap { namingMacroExpansionShortNameAliases(in: $0.source) })
            for (literal, source) in generated {
                var reported = declared
                for name in NamingMacroExpansionShortNameTypeFinder.names(in: Parser.parse(source: source))
                where reported.insert(name).inserted {
                    matches.append((literal: literal, name: name))
                }
            }
        }
    }
#endif
