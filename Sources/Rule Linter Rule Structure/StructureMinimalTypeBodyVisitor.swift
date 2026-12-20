public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `minimal type body` = Lint.Rule(
        id: "minimal type body",
        default: .warning,
        controls: [
            .init(
                id: "minimal type body function-local type",
                source: "func f() { struct Local { var value: Int; func read() -> Int { value } } }",
                path: "Tests/Structure Tests/Local.swift",
                expectation: .clean
            ),
            .init(
                id: "minimal type body method",
                source: "struct Value { func read() -> Int { 0 } }",
                path: "Sources/Structure Core/Value.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "minimal type body method in tests",
                source: "struct Value { func read() -> Int { 0 } }",
                path: "Tests/Structure Core Tests/Value.swift",
                expectation: .clean
            ),
            .init(
                id: "minimal type body storage and initializer",
                source: "struct Value { let raw: Int; init(raw: Int) { self.raw = raw } }",
                path: "Sources/Structure Core/Value.swift",
                expectation: .clean
            ),
            .init(
                id: "minimal type body override",
                source: "class Walker: Base { override func visit() -> Int { 0 } }",
                path: "Sources/Structure Core/Walker.swift",
                expectation: .clean
            ),
            .init(
                id: "minimal type body extension method",
                source: "extension Value { func read() -> Int { 0 } }",
                path: "Sources/Structure Core/Value+Read.swift",
                expectation: .clean
            ),
            .init(
                id: "minimal type body toolchain tracking",
                source: "struct Value<S> {\n    // WHY: a toolchain bug.\n    // TRACKING: rule-codes/toolchain-issues#9\n"
                    + "    typealias Element = S\n    let raw: Int\n}",
                path: "Sources/Structure Core/Value.swift",
                expectation: .clean
            ),
            .init(
                id: "minimal type body property wrapper",
                source: "@propertyWrapper struct Box { var storage: Int; "
                    + "var wrappedValue: Int { get { storage } set { storage = newValue } }; "
                    + "var projectedValue: Box { self } }",
                path: "Sources/Structure Core/Box.swift",
                expectation: .clean
            ),
            .init(
                id: "minimal type body init accessor",
                source: "struct Value { var raw: Int; var doubled: Int { "
                    + "@storageRestrictions(initializes: raw) init { raw = newValue / 2 } "
                    + "get { raw * 2 } set { raw = newValue / 2 } } }",
                path: "Sources/Structure Core/Value.swift",
                expectation: .clean
            ),
            .init(
                id: "minimal type body property wrapper other member",
                source: "@propertyWrapper struct Box { var wrappedValue: Int; var doubled: Int { wrappedValue * 2 } }",
                path: "Sources/Structure Core/Box.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "minimal type body app scene body",
                source: "import SwiftUI\n@main struct App: SwiftUI.App { let book = 0\n"
                    + "    var body: some Scene { WindowGroup { Text(\"\") } } }",
                path: "Hosts/Guestbook/App.swift",
                expectation: .clean
            ),
            .init(
                id: "minimal type body app other member",
                source: "import SwiftUI\n@main struct App: SwiftUI.App { var body: some Scene { WindowGroup { Text(title) } }\n"
                    + "    var title: String { \"\" }\n    func launch() {} }",
                path: "Hosts/Guestbook/App.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "minimal type body scene body outside the entry point",
                source: "import SwiftUI\nstruct Window: Scene { var body: some Scene { WindowGroup { Text(\"\") } } }",
                path: "Sources/Guestbook SwiftUI/Window.swift",
                expectation: .findings(1)
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            if source.file.name.path.split(separator: "/", omittingEmptySubsequences: true).dropLast().contains("Tests") {
                return []
            }
            let visitor = StructureMinimalTypeBodyVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter
            )
            return visitor.matches(in: source.tree)
        },
        repair: { source in
            guard let contents = structureMinimalTypeBodyFixed(source) else { return .unchanged }
            return .edits([.rewrite(path: source.path, contents: contents)])
        }
    )
}

@usableFromInline
internal let structureMinimalTypeBodyMessage: Swift::String =
    "[minimal type body] [API-IMPL-008]: type bodies MUST contain "
    + "ONLY stored properties, the canonical initializer(s), and "
    + "(for classes / ~Copyable types) `deinit`. Methods, computed "
    + "properties, static members, nested types, and protocol "
    + "conformances belong in extensions. Minimal bodies make storage "
    + "layout immediately visible and separate stable data from "
    + "evolving behavior."

internal func structureMinimalTypeBodyIsComputedProperty(_ node: VariableDeclSyntax) -> Swift::Bool {
    for binding in node.bindings {
        if let accessors = binding.accessorBlock {
            switch accessors.accessors {
            case .accessors(let accessorList):
                for accessor in accessorList {
                    switch accessor.accessorSpecifier.tokenKind {
                    case .keyword(.get), .keyword(.set),
                        .keyword(._read), .keyword(._modify):
                        return true

                    default:
                        continue
                    }
                }

            case .getter:
                return true
            }
        }
    }
    return false
}

internal func structureMinimalTypeBodyIsPropertyWrapperRequirement(
    _ variable: VariableDeclSyntax,
    in block: MemberBlockSyntax
) -> Swift::Bool {
    guard !structureMinimalTypeBodyIsStaticOrClassMember(variable.modifiers) else { return false }
    let attributes: AttributeListSyntax? =
        block.parent?.as(StructDeclSyntax.self)?.attributes
        ?? block.parent?.as(ClassDeclSyntax.self)?.attributes
        ?? block.parent?.as(EnumDeclSyntax.self)?.attributes
        ?? block.parent?.as(ActorDeclSyntax.self)?.attributes
    guard let attributes,
        attributes.contains(where: {
            $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "propertyWrapper"
        })
    else { return false }
    return variable.bindings.contains { binding in
        guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else {
            return false
        }
        return name == "wrappedValue" || name == "projectedValue"
    }
}

internal func structureMinimalTypeBodyIsAppSceneBody(
    _ variable: VariableDeclSyntax,
    in block: MemberBlockSyntax
) -> Swift::Bool {
    guard !structureMinimalTypeBodyIsStaticOrClassMember(variable.modifiers),
        let group = block.parent?.asProtocol((any DeclGroupSyntax).self),
        group.attributes.contains(where: { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "main" }),
        variable.bindings.count == 1,
        let binding = variable.bindings.first,
        binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text == "body",
        let type = binding.typeAnnotation?.type.as(SomeOrAnyTypeSyntax.self),
        type.someOrAnySpecifier.tokenKind == .keyword(.some)
    else { return false }
    let constraint = type.constraint.trimmedDescription
    return constraint == "Scene" || constraint == "SwiftUI.Scene"
}

internal func structureMinimalTypeBodyHasInitAccessor(_ variable: VariableDeclSyntax) -> Swift::Bool {
    variable.bindings.contains { binding in
        guard case .accessors(let accessors) = binding.accessorBlock?.accessors else { return false }
        return accessors.contains { $0.accessorSpecifier.tokenKind == .keyword(.`init`) }
    }
}

internal func structureMinimalTypeBodyIsStaticOrClassMember(
    _ modifiers: DeclModifierListSyntax
)
    -> Swift::Bool
{
    for modifier in modifiers {
        switch modifier.name.tokenKind {
        case .keyword(.static), .keyword(.class):
            return true

        default:
            continue
        }
    }
    return false
}

internal struct StructureMinimalTypeBodyVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
}

internal func structureMinimalTypeBodyIsTracked(_ member: MemberBlockItemSyntax) -> Swift::Bool {
    member.leadingTrivia.contains { piece in
        guard case .lineComment(let text) = piece else { return false }
        guard let marker = text.range(of: "TRACKING:") else { return false }
        let rest = text[marker.upperBound...]
        guard let issue = rest.range(of: "toolchain-issues#") else { return false }
        return rest[issue.upperBound...].first?.isNumber == true
    }
}

internal func structureMinimalTypeBodyHasExtensionPatternAttribute(
    _ attributes: AttributeListSyntax
) -> Swift::Bool {
    for attribute in attributes {
        guard let attr = attribute.as(AttributeSyntax.self) else { continue }
        let name = attr.attributeName.trimmedDescription
        if name == "resultBuilder" || name.hasSuffix(".resultBuilder") {
            return true
        }
        let leaf = name.split(separator: ".").last.map(Swift::String.init) ?? name
        guard let first = leaf.first, first.isUppercase else { continue }
        if structureMinimalTypeBodyNonMacroCapitalisedAttributes.contains(leaf) { continue }
        return true
    }
    return false
}

internal let structureMinimalTypeBodyNonMacroCapitalisedAttributes: Swift::Set<Swift::String> = [
    "MainActor",
    "NSCopying", "NSManaged", "NSApplicationMain",
    "UIApplicationMain",
    "IBOutlet", "IBAction", "IBDesignable", "IBInspectable", "IBSegueAction",
    "GKInspectable",
]

internal func structureMinimalTypeBodyIsLocal(_ node: Syntax) -> Swift::Bool {
    var current = node.parent
    while let candidate = current {
        if candidate.is(CodeBlockSyntax.self) || candidate.is(ClosureExprSyntax.self)
            || candidate.is(AccessorBlockSyntax.self)
        {
            return true
        }
        current = candidate.parent
    }
    return false
}

extension StructureMinimalTypeBodyVisitor {

    func matches(in tree: some SyntaxProtocol) -> [Diagnostic.Record] {
        Lint.Syntax.collect(Syntax.self, in: tree).flatMap { node -> [Diagnostic.Record] in
            guard let block = checkedBlock(node) else { return [] }
            return checkMembers(block).map(record)
        }
    }

    private func checkedBlock(_ node: Syntax) -> MemberBlockSyntax? {
        guard let group = node.asProtocol((any DeclGroupSyntax).self),
            node.is(StructDeclSyntax.self) || node.is(ClassDeclSyntax.self) || node.is(ActorDeclSyntax.self)
                || node.is(EnumDeclSyntax.self),
            !structureMinimalTypeBodyIsLocal(node),
            !structureMinimalTypeBodyHasExtensionPatternAttribute(group.attributes)
        else { return nil }
        if let classDecl = node.as(ClassDeclSyntax.self), structureExtendsVisitorFamily(classDecl.inheritanceClause) {
            return nil
        }
        return group.memberBlock
    }

    private func record(at position: AbsolutePosition) -> Diagnostic.Record {
        let location = converter.location(for: position)
        return Diagnostic.Record(
            location: Source.Location(
                fileID: source.name.id,
                filePath: source.name.path,
                line: Text.Line.Number(UInt(location.line)),
                column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
            ),
            severity: severity,
            identifier: "minimal type body",
            message: structureMinimalTypeBodyMessage
        )
    }

    private func checkMembers(_ block: MemberBlockSyntax) -> [AbsolutePosition] {
        var positions: [AbsolutePosition] = []
        func emit(at position: AbsolutePosition) { positions.append(position) }
        for member in Lint.Syntax.Conditional.members(block) {
            if structureMinimalTypeBodyIsTracked(member) { continue }
            let decl = member.decl
            if let modifiers = decl.asProtocol((any WithModifiersSyntax).self)?.modifiers,
                modifiers.contains(where: { $0.name.tokenKind == .keyword(.override) })
            {
                continue
            }
            if let variable = decl.as(VariableDeclSyntax.self) {
                if structureMinimalTypeBodyIsPropertyWrapperRequirement(variable, in: block)
                    || structureMinimalTypeBodyIsAppSceneBody(variable, in: block)
                    || structureMinimalTypeBodyHasInitAccessor(variable)
                {
                    continue
                }
                if structureMinimalTypeBodyIsStaticOrClassMember(variable.modifiers) {
                    emit(at: variable.bindingSpecifier.positionAfterSkippingLeadingTrivia)
                } else if structureMinimalTypeBodyIsComputedProperty(variable) {
                    emit(at: variable.bindingSpecifier.positionAfterSkippingLeadingTrivia)
                }
                continue
            }
            if let function = decl.as(FunctionDeclSyntax.self) {
                emit(at: function.funcKeyword.positionAfterSkippingLeadingTrivia)
                continue
            }
            if let subscriptDecl = decl.as(SubscriptDeclSyntax.self) {
                emit(at: subscriptDecl.subscriptKeyword.positionAfterSkippingLeadingTrivia)
                continue
            }
            if let typealiasDecl = decl.as(TypeAliasDeclSyntax.self) {
                let aliasName = typealiasDecl.name.text
                if structureIsProtocolSentinelName(aliasName) {
                    continue
                }
                emit(at: typealiasDecl.typealiasKeyword.positionAfterSkippingLeadingTrivia)
                continue
            }
            if let nested = decl.as(StructDeclSyntax.self) {
                if structureMinimalTypeBodyHasExtensionPatternAttribute(nested.attributes) {
                    continue
                }
                emit(at: nested.structKeyword.positionAfterSkippingLeadingTrivia)
                continue
            }
            if let nested = decl.as(ClassDeclSyntax.self) {
                if structureMinimalTypeBodyHasExtensionPatternAttribute(nested.attributes) {
                    continue
                }
                emit(at: nested.classKeyword.positionAfterSkippingLeadingTrivia)
                continue
            }
            if let nested = decl.as(EnumDeclSyntax.self) {
                if structureMinimalTypeBodyHasExtensionPatternAttribute(nested.attributes) {
                    continue
                }
                emit(at: nested.enumKeyword.positionAfterSkippingLeadingTrivia)
                continue
            }
            if let nested = decl.as(ActorDeclSyntax.self) {
                if structureMinimalTypeBodyHasExtensionPatternAttribute(nested.attributes) {
                    continue
                }
                emit(at: nested.actorKeyword.positionAfterSkippingLeadingTrivia)
                continue
            }
            if let nested = decl.as(ProtocolDeclSyntax.self) {
                emit(at: nested.protocolKeyword.positionAfterSkippingLeadingTrivia)
                continue
            }
        }
        return positions
    }
}
