internal import Lint
internal import Linter_Rule_Scope
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

internal struct `Testing Outline` {
    private(set) var suites: [Suite] = []
    private(set) var tests: [(position: AbsolutePosition, names: [Swift::String])] = []

    init(of tree: some SyntaxProtocol) {
        var types: [Suite] = []
        Lint.Syntax.walk(in: tree) { node in
            if let function = node.as(FunctionDeclSyntax.self) {
                if testingHasAttribute(function.attributes, named: "Test") {
                    tests.append((function.name.positionAfterSkippingLeadingTrivia, Self.names(of: Syntax(function))))
                }
                return .skipChildren
            }
            if let type = Self.type(node) {
                types.append(
                    Suite(
                        names: Self.names(of: node) + [Manifest.Test.plain(type.name.text)],
                        top: Self.isTop(node),
                        marked: testingHasAttribute(type.attributes, named: "Suite"),
                        position: type.name.positionAfterSkippingLeadingTrivia
                    )
                )
            }
            return node.is(ClosureExprSyntax.self) || node.is(AccessorBlockSyntax.self) ? .skipChildren : .visitChildren
        }
        let holders = Swift::Set(tests.map(\.names))
        suites = types.filter { $0.marked || holders.contains($0.names) }
    }
}

extension `Testing Outline` {
    var isEmpty: Swift::Bool { suites.isEmpty && tests.isEmpty }

    var loose: [AbsolutePosition] {
        let held = Swift::Set(suites.map(\.names))
        return tests.filter { !held.contains($0.names) }.map(\.position)
    }

    func keepsForm(named name: Swift::String) -> Swift::Bool {
        !suites.isEmpty && loose.isEmpty && suites.allSatisfy { $0.top && $0.name == name }
    }

    static func type(_ node: Syntax) -> (attributes: AttributeListSyntax, name: TokenSyntax)? {
        guard
            node.is(StructDeclSyntax.self) || node.is(EnumDeclSyntax.self)
                || node.is(ClassDeclSyntax.self) || node.is(ActorDeclSyntax.self),
            let attributes = node.asProtocol((any WithAttributesSyntax).self)?.attributes,
            let name = node.asProtocol((any NamedDeclSyntax).self)?.name
        else { return nil }
        return (attributes, name)
    }

    static func names(of node: Syntax) -> [Swift::String] {
        var names: [Swift::String] = []
        var current = node.parent
        while let candidate = current {
            if let extended = candidate.as(ExtensionDeclSyntax.self) {
                return TestingUntimedTestVisitor.components(extended.extendedType.trimmedDescription) + names
            }
            if let type = type(candidate) { names.insert(Manifest.Test.plain(type.name.text), at: 0) }
            current = candidate.parent
        }
        return names
    }

    static func isTop(_ node: Syntax) -> Swift::Bool {
        var current = node.parent
        while let candidate = current {
            if candidate.is(MemberBlockSyntax.self) || candidate.is(FunctionDeclSyntax.self) { return false }
            current = candidate.parent
        }
        return true
    }
}
