public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {

    public static let `method sugar` = Lint.Rule(
        id: "method sugar",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "method sugar logic in a method",
                source: "struct Sample { let value: Int\n  func doubled() -> Int { value * 2 }\n}",
                path: "Sources/Core/Sample.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "method sugar logic in a computed property",
                source: "extension Sample {\n  var doubled: Int { value * 2 }\n  var stored: Int = 0\n  var observed: Int = 0 { didSet {} }\n}",
                path: "Sources/Core/Sample.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "method sugar forwarding",
                source: "extension Sample {\n  static func doubled(_ sample: Self) -> Int { sample.value * 2 }\n"
                    + "  func doubled() -> Int { Self.doubled(self) }\n"
                    + "  mutating func reset() { Self.reset(&self) }\n"
                    + "  func scaled(by factor: Int) throws -> Int { try Sample.scaled(self, by: factor) }\n"
                    + "  var label: Label { .init(self) }\n"
                    + "  var text: String { String(describing: self) }\n"
                    + "  var other: Other { return Other(self) }\n"
                    + "  var crashes: Crashes {\n    get { self[Crashes.Dependency.self] }\n    set { self[Crashes.Dependency.self] = newValue }\n  }\n}",
                path: "Sources/Core/Sample.swift",
                expectation: .clean
            ),
            .init(
                id: "method sugar computed property forwarding to a static",
                source: "extension Sample {\n  var doubled: Int { Self.doubled(self) }\n"
                    + "  var scaled: Int { Sample.scaled(self, by: 2) }\n"
                    + "  var label: Label { .init(self) }\n"
                    + "  var other: Other { Other.init(self, by: 2) }\n}",
                path: "Sources/Core/Sample.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "method sugar forwarding without self",
                source: "extension Sample {\n  func doubled() -> Int { Self.doubled(value) }\n  var label: Label { .init() }\n}",
                path: "Sources/Core/Sample.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "method sugar statement builders",
                source: "extension SQL.Where where From == Delivery.Message.Record {\n  func of(_ id: Delivery.Message.ID) -> Self {\n    self.where { $0.id.eq(id.text) }\n  }\n"
                    + "  func cancel(at moment: Int) -> SQL.UpdateOf<From> {\n    update { $0.cancelled = #bind(moment) }\n  }\n}\n"
                    + "extension Delivery.Message.Record.Definition {\n  var made: SQL.Where<Delivery.Attempt.Record> { Delivery.Attempt.Record.where { $0.message.eq(id) } }\n"
                    + "  var open: some SQL.Query.Expression<Bool> { cancelled.is(nil) }\n}",
                path: "Sources/Delivery SQL/Delivery.Message.Record.swift",
                expectation: .clean
            ),
            .init(
                id: "method sugar real logic beside a statement builder",
                source: "extension SQL.Where where From == Delivery.Message.Record {\n  func of(_ id: Int) -> Self {\n    self.where { $0.id.eq(id) }\n  }\n}\n"
                    + "extension Delivery.Message {\n  func total() -> Int { count * 2 }\n}",
                path: "Sources/Delivery SQL/Delivery.Message.Record.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "method sugar shells are free",
                source: "extension Monitor.State {\n  mutating func project(now: Date) { projection = .init(self, now: now) ; count += 1 }\n}",
                path: "Sources/App Feature/Monitor.State.swift",
                expectation: .clean
            ),
            .init(
                id: "method sugar composition is a shell",
                source: "extension Dependency.Values {\n  mutating func bootstrap() { spindles = .live; sessions = .local }\n}",
                path: "Sources/App/Dependency.Values.swift",
                expectation: .clean,
                files: ["Sources/App Feature/Monitor.swift": "struct Monitor {}"]
            ),
            .init(
                id: "method sugar tests and hosts are free",
                source: "struct Suite {\n  func store() -> Int { 1 + 1 }\n}",
                path: "Tests/App Tests/Suite.swift",
                expectation: .clean
            ),
            .init(
                id: "method sugar actor",
                source: "actor Sampler {\n  func run() { count += 1 }\n}",
                path: "Sources/Core/Sampler.swift",
                expectation: .clean
            ),
            .init(
                id: "method sugar actor extension",
                source: "extension Sampler {\n  func run() { count += 1 }\n}",
                path: "Sources/Core/Sampler+Run.swift",
                expectation: .clean,
                files: ["Sources/Core/Sampler.swift": "actor Sampler {}"]
            ),
            .init(
                id: "method sugar protocol requirement and default",
                source: "protocol Interface {\n  func run()\n}\nextension Interface {\n  func run() { print(1) }\n}",
                path: "Sources/Core/Interface.swift",
                expectation: .clean
            ),
            .init(
                id: "method sugar witness",
                source: "struct Live: Interface {\n  func run() { print(1) }\n  func helper() { print(2) }\n}",
                path: "Sources/Core/Live.swift",
                expectation: .findings(1),
                files: ["Sources/Core/Interface.swift": "protocol Interface { func run() }"]
            ),
            .init(
                id: "method sugar standard witnesses",
                source: "extension Report {\n  func hash(into hasher: inout Hasher) { hasher.combine(1) }\n"
                    + "  var description: String { \"\\(1)\" }\n  var id: Int { 1 + 1 }\n  func digest() -> String { \"\" + \"\" }\n}",
                path: "Sources/Core/Report.swift",
                expectation: .findings(1),
                files: ["Sources/Core/Report+Type.swift": "struct Report: Hashable, CustomStringConvertible, Identifiable {}"]
            ),
            .init(
                id: "method sugar framework witness in an extension of the conforming type",
                source: "extension Subscriber {\n  func didReceive(_ payloads: [MXDiagnosticPayload]) { print(1) }\n}",
                path: "Sources/Core MetricKit/Subscriber.swift",
                expectation: .clean,
                files: ["Sources/Core MetricKit/Subscriber+Type.swift": "final class Subscriber: NSObject, MXMetricManagerSubscriber {}"]
            ),
            .init(
                id: "method sugar witness through a refining protocol",
                source: "extension Bridge {\n  func standardUserDriverWillFinishUpdateSession() { print(1) }\n}",
                path: "Sources/Core Platform/Bridge.swift",
                expectation: .clean,
                files: [
                    "Sources/Core Platform/Bridge+Type.swift": "final class Bridge: NSObject, @MainActor Delegate {}",
                    "Sources/Core Platform/Delegate.swift": "@MainActor protocol Delegate: SPUUpdaterDelegate, SPUStandardUserDriverDelegate {}",
                ]
            ),
            .init(
                id: "method sugar witness through a refinement named like its parent",
                source: "struct Gallery: Launch.Film {\n  var palette: Int { 1 + 1 }\n  func helper() { print(2) }\n}",
                path: "Sources/Core/Gallery.swift",
                expectation: .findings(1),
                files: [
                    "Sources/Core/Launch.Film.swift": "extension Launch {\n  protocol Film: Montage.Film { var palette: Int { get } }\n}",
                    "Sources/Core/Montage.Film.swift": "extension Montage {\n  protocol Film { var body: Int { get } }\n}",
                ]
            ),
            .init(
                id: "method sugar witness through a refinement named like a parent in another package",
                source: "struct Forest: Fairytale.Place {\n  var body: Int { 1 + 1 }\n}",
                path: "Sources/Core/Forest.swift",
                expectation: .clean,
                files: ["Sources/Core/Fairytale.Place.swift": "extension Fairytale {\n  protocol Place: Story.Painting.Place {}\n}"]
            ),
            .init(
                id: "method sugar nested type named like another",
                source: "extension Activation.State {\n  mutating func refresh() { count += 1 }\n}",
                path: "Sources/Core/Activation.swift",
                expectation: .findings(1),
                files: [
                    "Sources/Core/Activation+Type.swift": "struct Activation { struct State {} }",
                    "Sources/Core/Session.swift": "enum Session { enum State: String, Codable { case on } }",
                ]
            ),
            .init(
                id: "method sugar primary target beside its feature",
                source: "struct Book {\n  var title: String { \"\" + \"\" }\n}",
                path: "Sources/Acme Books/Book.swift",
                expectation: .findings(1),
                files: ["Sources/Acme Books Feature/Shelf.swift": "import Acme_Books"]
            ),
            .init(
                id: "method sugar override objc and coordinator",
                source: "final class Window: NSPanel {\n  override func close() { print(1) }\n  @objc func quit() { print(1) }\n}\n"
                    + "extension Field {\n  final class Coordinator {\n    func changed() { print(1) }\n  }\n}",
                path: "Sources/Core AppKit/Window.swift",
                expectation: .clean
            ),
            .init(
                id: "method sugar local and free",
                source: "func free() {}\nstruct Sample {\n  static func run() {\n    func local() { print(1) }\n  }\n}",
                path: "Sources/Core/Sample.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard Lint.Rule.Sugar.isCore(source.path) else { return [] }
            return Lint.Rule.Sugar.members(in: source.tree, index: source.index).map { member in
                let location = source.converter.location(for: member.position)
                return Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "method sugar",
                    message: Lint.Rule.Sugar.message(member.name)
                )
            }
        }
    )
}

extension Lint.Rule {

    public enum Sugar {}
}

extension Lint.Rule.Sugar {

    static func message(_ name: Swift::String) -> Swift::String {
        "[method sugar]: `\(name)` holds logic in a method or computed property of a core target. The core's "
            + "implementation is extension initializers (one semantic type into another) and static functions; a computed "
            + "property is exactly `.init(self…)`, a transformation, never `Self.f(self)`; a method is sugar, a single call "
            + "passing `self`: `Self.f(self, …)`, `Self.f(&self, …)`, `.init(self)`. Where code does not fit, decompose it. "
            + "Shells (Feature, SwiftUI, the composition target, tests and hosts) write methods freely. Exempt: actors, "
            + "protocol requirements and their witnesses, `override`, `@objc`, coordinators."
    }

    static func isCore(_ path: Lint.Source.Path) -> Swift::Bool {
        guard !Lint.Scope.Target.isTest(path), let target = Lint.Scope.Target.name(of: path) else { return false }
        let role = target.split(separator: " ").last.map(Swift::String.init) ?? target
        return !["Feature", "SwiftUI", "App", "Server"].contains(role)
    }

    static func members(in tree: SourceFileSyntax, index: Lint.Source.Index) -> [Member] {
        Self.collect(in: tree).filter { Self.isLoadBearing($0, index: index) }
    }

    static func isLoadBearing(_ member: Member, index: Lint.Source.Index) -> Swift::Bool {
        guard let owner = Self.owner(of: member.declaration), !Self.isExempt(member) else { return false }
        if let body = member.body, Self.isSugar(body, property: member.isProperty) { return false }
        if Self.buildsStatement(member, owner: owner) { return false }
        switch owner {
        case .actor, .protocol:
            return false

        case .extension(let type, let named), .type(let type, let named):
            if Self.isProtocol(type, index: index, file: member.declaration.root) { return false }
            if Self.leaf(type) == "Coordinator" { return false }
            if index.protocols(reachableFrom: type).contains("Actor") { return false }
            if index.witnesses(requirement: member.name, on: type) { return false }
            let conformances = Swift::Set(named).union(index.conformances[type] ?? [])
            return !conformances.contains { Self.isWitness(member.name, of: $0, index: index) }
        }
    }

    static func buildsStatement(_ member: Member, owner: Owner) -> Swift::Bool {
        guard let body = member.body, body.count == 1 else { return false }
        let returned: Swift::String? =
            if let function = member.declaration.as(FunctionDeclSyntax.self) {
                function.signature.returnClause?.type.trimmedDescription
            } else if let variable = member.declaration.as(VariableDeclSyntax.self) {
                variable.bindings.first?.typeAnnotation?.type.trimmedDescription
            } else {
                nil
            }
        guard let returned else { return false }
        if returned.contains("SQL.") { return true }
        if case .extension(let type, _) = owner, type.hasPrefix("SQL."), returned == "Self" { return true }
        return false
    }

    static func isSugar(_ items: CodeBlockItemListSyntax, property: Swift::Bool) -> Swift::Bool {
        guard items.count == 1, let item = items.first else { return false }
        let expression: ExprSyntax? =
            if let statement = item.item.as(ReturnStmtSyntax.self) {
                statement.expression
            } else {
                item.item.as(ExprSyntax.self)
            }
        guard var expression else { return false }
        if let subscripted = expression.as(SubscriptCallExprSyntax.self) {
            return subscripted.calledExpression.trimmedDescription == "self"
        }
        while true {
            if let wrapped = expression.as(TryExprSyntax.self) {
                expression = wrapped.expression
            } else if let wrapped = expression.as(AwaitExprSyntax.self) {
                expression = wrapped.expression
            } else {
                break
            }
        }
        guard let call = expression.as(FunctionCallExprSyntax.self),
            property ? Self.isInitializer(call.calledExpression) : Self.isStaticOrInitializer(call.calledExpression)
        else {
            return false
        }
        return call.arguments.contains { argument in
            let text = argument.expression.trimmedDescription
            return text == "self" || text == "&self"
        }
    }

    static func isStaticOrInitializer(_ callee: ExprSyntax) -> Swift::Bool {
        if let member = callee.as(MemberAccessExprSyntax.self) {
            guard let base = member.base else { return member.declName.baseName.text == "init" }
            return Self.isType(base.trimmedDescription)
        }
        if let reference = callee.as(DeclReferenceExprSyntax.self) {
            return Self.isType(reference.baseName.text)
        }
        if let specialized = callee.as(GenericSpecializationExprSyntax.self) {
            return Self.isStaticOrInitializer(specialized.expression)
        }
        return false
    }

    static func isInitializer(_ callee: ExprSyntax) -> Swift::Bool {
        if let member = callee.as(MemberAccessExprSyntax.self) {
            let name = member.declName.baseName.text
            return name == "init" || Self.isType(name)
        }
        if let reference = callee.as(DeclReferenceExprSyntax.self) {
            return Self.isType(reference.baseName.text)
        }
        if let specialized = callee.as(GenericSpecializationExprSyntax.self) {
            return Self.isInitializer(specialized.expression)
        }
        return false
    }

    static func isType(_ text: Swift::String) -> Swift::Bool {
        guard let leaf = text.split(separator: ".").last, let first = leaf.first else { return false }
        return first.isUppercase || leaf == "Self"
    }

    static let markers: Swift::Set<Swift::String> = [
        "Sendable", "Equatable", "Comparable", "CaseIterable", "BitwiseCopyable",
        "Copyable", "Escapable", "Error", "SendableMetatype", "NSObject",
        "String", "Character", "Int", "Int8", "Int16", "Int32", "Int64", "UInt", "UInt8", "UInt16", "UInt32",
        "UInt64", "Double", "Float",
    ]

    static let witnesses: [Swift::String: Swift::Set<Swift::String>] = [
        "Identifiable": ["id"],
        "Hashable": ["hash", "hashValue"],
        "Encodable": ["encode"],
        "Decodable": [],
        "Codable": ["encode"],
        "RawRepresentable": ["rawValue"],
        "CustomStringConvertible": ["description"],
        "CustomDebugStringConvertible": ["debugDescription"],
        "LosslessStringConvertible": ["description"],
        "LocalizedError": ["errorDescription", "failureReason", "recoverySuggestion", "helpAnchor"],
        "OptionSet": [],
        "Sequence": ["makeIterator"],
        "IteratorProtocol": ["next"],
        "AsyncSequence": ["makeAsyncIterator"],
        "AsyncIteratorProtocol": ["next"],
        "View": ["body"],
        "App": ["body"],
        "Scene": ["body"],
        "Commands": ["body"],
        "ToolbarContent": ["body"],
        "ViewModifier": ["body"],
        "ButtonStyle": ["makeBody"],
        "PrimitiveButtonStyle": ["makeBody"],
        "ToggleStyle": ["makeBody"],
        "LabelStyle": ["makeBody"],
        "DisclosureGroupStyle": ["makeBody"],
        "GroupBoxStyle": ["makeBody"],
        "MenuStyle": ["makeBody"],
        "ProgressViewStyle": ["makeBody"],
        "Layout": ["sizeThatFits", "placeSubviews", "makeCache", "updateCache", "spacing", "explicitAlignment"],
    ]

    static func isProtocol(_ type: Swift::String, index: Lint.Source.Index, file: Syntax) -> Swift::Bool {
        let leaf = Self.leaf(type)
        if index.requirements[type] != nil || index.requirements[leaf] != nil { return true }
        guard let file = file.as(SourceFileSyntax.self) else { return false }
        let protocols = Self.protocols(in: file)
        return protocols.contains(type) || protocols.contains(leaf)
    }

    static func isWitness(
        _ name: Swift::String,
        of conformance: Swift::String,
        index: Lint.Source.Index,
        asked: Swift::Set<Swift::String> = []
    ) -> Swift::Bool {
        let leaf = Self.leaf(conformance)
        if Self.markers.contains(leaf) { return false }
        if let names = Self.witnesses[leaf] { return names.contains(name) }
        guard let names = index.requirements[conformance] else { return true }
        let asked = asked.union([conformance])
        return names.contains(name)
            || Self.parents(of: conformance, index: index).contains {
                !asked.contains($0) && Self.isWitness(name, of: $0, index: index, asked: asked)
            }
    }

    static func parents(of conformance: Swift::String, index: Lint.Source.Index) -> Swift::Set<Swift::String> {
        if let written = index.refinements[conformance], conformance.contains(".") { return written }
        let leaves = index.conformances[conformance] ?? []
        guard leaves.contains(conformance) else { return leaves }
        let written = index.refinements.filter { Self.leaf($0.key) == conformance }.values
            .reduce(into: Swift::Set<Swift::String>()) { $0.formUnion($1) }
        return leaves.subtracting([conformance]).union(written)
    }

    static func isExempt(_ member: Member) -> Swift::Bool {
        let modifiers = Swift::Set(member.modifiers.map(\.name.text))
        if !modifiers.isDisjoint(with: ["static", "class", "override"]) { return true }
        return member.attributes.contains { element in
            guard case .attribute(let attribute) = element else { return false }
            let name = attribute.attributeName.trimmedDescription
            return name == "objc" || name == "IBAction" || name == "Test" || name == "Testing.Test"
        }
    }

    static func owner(of declaration: Syntax) -> Owner? {
        guard let members = declaration.parent?.parent?.as(MemberBlockItemListSyntax.self),
            let owner = members.parent?.parent
        else { return nil }
        if owner.is(ActorDeclSyntax.self) { return .actor }
        if owner.is(ProtocolDeclSyntax.self) { return .protocol }
        if let node = owner.as(ExtensionDeclSyntax.self) {
            return .extension(node.extendedType.trimmedDescription, named: Self.conformances(node.inheritanceClause))
        }
        if let node = owner.as(StructDeclSyntax.self) {
            return .type(node.name.text, named: Self.conformances(node.inheritanceClause))
        }
        if let node = owner.as(EnumDeclSyntax.self) {
            return .type(node.name.text, named: Self.conformances(node.inheritanceClause))
        }
        if let node = owner.as(ClassDeclSyntax.self) {
            return .type(node.name.text, named: Self.conformances(node.inheritanceClause))
        }
        return nil
    }

    static func protocols(in file: SourceFileSyntax) -> Swift::Set<Swift::String> {
        Swift::Set(
            file.tokens(viewMode: .sourceAccurate).compactMap { token in
                token.parent?.as(ProtocolDeclSyntax.self).flatMap { $0.name == token ? token.text : nil }
            }
        )
    }

    static func conformances(_ clause: InheritanceClauseSyntax?) -> [Swift::String] {
        clause?.inheritedTypes.map { Self.leaf($0.type.trimmedDescription) } ?? []
    }

    static func leaf(_ type: Swift::String) -> Swift::String {
        type.split(separator: ".").last.map(Swift::String.init) ?? type
    }

    static func getter(_ block: AccessorBlockSyntax) -> CodeBlockItemListSyntax?? {
        switch block.accessors {
        case .getter(let items):
            return .some(items)

        case .accessors(let accessors):
            let kinds = accessors.map(\.accessorSpecifier.tokenKind)
            guard kinds.contains(.keyword(.get)) || kinds.contains(.keyword(.set)) else { return nil }
            return .some(accessors.first { $0.accessorSpecifier.tokenKind == .keyword(.get) }?.body?.statements)
        }
    }

}
