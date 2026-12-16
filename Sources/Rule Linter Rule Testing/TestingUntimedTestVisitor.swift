internal import SwiftSyntax

internal final class TestingUntimedTestVisitor: SyntaxVisitor {
    private var context: [[Swift::String]] = [[]]
    private var tests: [(node: FunctionDeclSyntax, context: [Swift::String])] = []
    private var limited: Swift::Set<[Swift::String]> = []
    private var functions: [Swift::String: [FunctionDeclSyntax]] = [:]

    init() {
        super.init(viewMode: .sourceAccurate)
    }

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
            let scan = TestingUntimedTestSignal(helpers: Swift::Set(functions.keys))
            scan.walk(body)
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

    private func enter(_ attributes: AttributeListSyntax, name: TokenSyntax) -> SyntaxVisitorContinueKind {
        let qualified = (context.last ?? []) + [TestingUncheckedTestVisitor.plain(name)]
        if let suite = TestingUncheckedTestVisitor.attribute(attributes, named: "Suite"), Self.limits(suite) {
            limited.insert(qualified)
        }
        context.append(qualified)
        return .visitChildren
    }

    override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
        context.append(Self.components(node.extendedType.trimmedDescription))
        return .visitChildren
    }

    override func visitPost(_ node: ExtensionDeclSyntax) { context.removeLast() }

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind { enter(node.attributes, name: node.name) }

    override func visitPost(_ node: StructDeclSyntax) { context.removeLast() }

    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind { enter(node.attributes, name: node.name) }

    override func visitPost(_ node: EnumDeclSyntax) { context.removeLast() }

    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind { enter(node.attributes, name: node.name) }

    override func visitPost(_ node: ClassDeclSyntax) { context.removeLast() }

    override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind { enter(node.attributes, name: node.name) }

    override func visitPost(_ node: ActorDeclSyntax) { context.removeLast() }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        if TestingUncheckedTestVisitor.attribute(node.attributes, named: "Test") != nil {
            tests.append((node, context.last ?? []))
        } else {
            functions[TestingUncheckedTestVisitor.plain(node.name), default: []].append(node)
        }
        return .skipChildren
    }
}
