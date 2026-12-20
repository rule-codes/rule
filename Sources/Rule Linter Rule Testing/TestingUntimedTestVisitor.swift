internal import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

internal struct TestingUntimedTestVisitor {
    private var tests: [(node: FunctionDeclSyntax, context: [Swift::String])] = []
    private var limited: Swift::Set<[Swift::String]> = []
    private var functions: [Swift::String: [FunctionDeclSyntax]] = [:]

    init(in tree: some SyntaxProtocol) {
        Lint.Syntax.walk(in: tree) { node in
            if let function = node.as(FunctionDeclSyntax.self) {
                if TestingUncheckedTestVisitor.attribute(function.attributes, named: "Test") != nil {
                    tests.append((function, Self.context(of: Syntax(function))))
                } else {
                    functions[TestingUncheckedTestVisitor.plain(function.name), default: []].append(function)
                }
                return .skipChildren
            }
            if let type = Self.type(node),
                let suite = TestingUncheckedTestVisitor.attribute(type.attributes, named: "Suite"),
                Self.limits(suite)
            {
                limited.insert(Self.context(of: node, including: true))
            }
            return .visitChildren
        }
    }
}

extension TestingUntimedTestVisitor {

    func untimed() -> [(position: AbsolutePosition, message: Swift::String)] {
        tests.compactMap { node, context in
            if let attribute = TestingUncheckedTestVisitor.attribute(node.attributes, named: "Test"), Self.limits(attribute) {
                return nil
            }
            for count in 1...max(context.count, 1) where limited.contains(Swift::Array(context.prefix(count))) {
                return nil
            }
            let awaits = node.signature.effectSpecifiers?.asyncSpecifier != nil
            guard let signal = signal(of: node) ?? (awaits ? "is `async`" : nil) else { return nil }
            let name = TestingUncheckedTestVisitor.plain(node.name)
            return (
                node.name.positionAfterSkippingLeadingTrivia,
                "[untimed test]: the test `\(name)` \(signal) and has no time limit, so a deadlock in it, or an "
                    + "awaited task that never finishes, hangs the run until the runner stops it. Add "
                    + "`.timeLimit(.minutes(1))` to its `@Test`, or to an enclosing `@Suite` in this file."
            )
        }
    }

    private func signal(of test: FunctionDeclSyntax) -> Swift::String? {
        var visited: Swift::Set<SyntaxIdentifier> = [test.id]
        var queue: [FunctionDeclSyntax] = [test]
        while !queue.isEmpty {
            let function = queue.removeFirst()
            guard let body = function.body else { continue }
            let scan = TestingUntimedTestSignal(helpers: Swift::Set(functions.keys), in: body)
            if let found = scan.found { return found }
            for name in scan.called {
                for helper in functions[name] ?? [] where !visited.contains(helper.id) {
                    visited.insert(helper.id)
                    queue.append(helper)
                }
            }
        }
        return nil
    }

    static func limits(_ attribute: AttributeSyntax) -> Swift::Bool {
        TestingUncheckedTestVisitor.traits(of: attribute).contains { name, _ in name == "timeLimit" }
    }

    static func components(_ text: Swift::String) -> [Swift::String] {
        var parts: [Swift::String] = []
        var part = ""
        var quoted = false
        var depth = 0
        for character in text {
            switch character {
            case "`": quoted.toggle()
            case "<" where !quoted: depth += 1
            case ">" where !quoted: depth -= 1

            case "." where !quoted && depth == 0:
                parts.append(part)
                part = ""

            case " " where !quoted, "\n" where !quoted: continue
            default: if depth == 0 { part.append(character) }
            }
        }
        parts.append(part)
        return parts
    }

    private static func type(_ node: Syntax) -> (attributes: AttributeListSyntax, name: TokenSyntax)? {
        guard
            node.is(StructDeclSyntax.self) || node.is(EnumDeclSyntax.self)
                || node.is(ClassDeclSyntax.self) || node.is(ActorDeclSyntax.self),
            let attributes = node.asProtocol((any WithAttributesSyntax).self)?.attributes,
            let name = node.asProtocol((any NamedDeclSyntax).self)?.name
        else { return nil }
        return (attributes, name)
    }

    private static func context(of node: Syntax, including: Swift::Bool = false) -> [Swift::String] {
        var enclosing: [Syntax] = []
        var current = including ? node : node.parent
        while let candidate = current {
            enclosing.append(candidate)
            current = candidate.parent
        }
        var context: [Swift::String] = []
        for candidate in enclosing.reversed() {
            if let extensionDecl = candidate.as(ExtensionDeclSyntax.self) {
                context = components(extensionDecl.extendedType.trimmedDescription)
            } else if let type = type(candidate) {
                context += [TestingUncheckedTestVisitor.plain(type.name)]
            }
        }
        return context
    }
}
