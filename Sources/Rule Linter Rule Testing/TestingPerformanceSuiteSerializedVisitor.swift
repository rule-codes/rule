public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `performance suite serialized` = Lint.Rule(
        id: "performance suite serialized",
        default: .warning,
        controls: [
            .init(
                id: "performance suite serialized missing trait",
                source: "@Suite struct Performance {}",
                path: "Tests/Testing Tests/Performance Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "performance suite serialized trait",
                source: "@Suite(.serialized) struct Performance {}",
                path: "Tests/Testing Tests/Performance Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "performance suite serialized different suite",
                source: "@Suite struct Benchmark {}",
                path: "Tests/Testing Tests/Benchmark Tests.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let visitor = TestingPerformanceSuiteSerializedVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter
            )
            return visitor.matches(in: source.tree)
        }
    )
}

@usableFromInline
internal let testingPerformanceSuiteSerializedMessage: Swift::String =
    "[performance suite serialized] [SWIFT-TEST-004]: performance suites MUST "
    + "carry `.serialized` to prevent parallel execution variance from polluting "
    + "timing measurements."

internal struct TestingPerformanceSuiteSerializedVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
}

extension TestingPerformanceSuiteSerializedVisitor {

    func matches(in tree: some SyntaxProtocol) -> [Diagnostic.Record] {
        Lint.Syntax.collect(Syntax.self, in: tree).compactMap { node in
            guard
                node.is(StructDeclSyntax.self) || node.is(EnumDeclSyntax.self) || node.is(ClassDeclSyntax.self)
                    || node.is(ActorDeclSyntax.self),
                let group = node.asProtocol((any DeclGroupSyntax).self),
                let name = node.asProtocol((any NamedDeclSyntax).self)?.name
            else { return nil }
            return check(name: name, attributes: group.attributes, members: group.memberBlock.members)
        }
    }

    private func suiteAttribute(_ attributes: AttributeListSyntax) -> AttributeSyntax? {
        for attribute in attributes {
            guard let attr = attribute.as(AttributeSyntax.self) else { continue }
            if attr.attributeName.trimmedDescription == "Suite" { return attr }
        }
        return nil
    }

    private func mentionsSerialized(_ attribute: AttributeSyntax) -> Swift::Bool {
        guard case .argumentList(let arguments) = attribute.arguments else { return false }
        for argument in arguments {
            if let member = argument.expression.as(MemberAccessExprSyntax.self),
                member.declName.baseName.text == "serialized"
            {
                return true
            }
        }
        return false
    }

    private func hasTestFunction(_ members: MemberBlockItemListSyntax) -> Swift::Bool {
        for member in members {
            guard let function = member.decl.as(FunctionDeclSyntax.self) else { continue }
            for attribute in function.attributes {
                guard let attr = attribute.as(AttributeSyntax.self) else { continue }
                if attr.attributeName.trimmedDescription == "Test" { return true }
            }
        }
        return false
    }

    private func check(
        name: TokenSyntax,
        attributes: AttributeListSyntax,
        members: MemberBlockItemListSyntax
    ) -> Diagnostic.Record? {
        guard name.text == "Performance" else { return nil }
        if let attribute = suiteAttribute(attributes) {
            guard !mentionsSerialized(attribute) else { return nil }
        } else {
            guard hasTestFunction(members) else { return nil }
        }
        let location = converter.location(for: name.positionAfterSkippingLeadingTrivia)
        return Diagnostic.Record(
            location: Source.Location(
                fileID: source.name.id,
                filePath: source.name.path,
                line: Text.Line.Number(UInt(location.line)),
                column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
            ),
            severity: severity,
            identifier: "performance suite serialized",
            message: testingPerformanceSuiteSerializedMessage
        )
    }
}
