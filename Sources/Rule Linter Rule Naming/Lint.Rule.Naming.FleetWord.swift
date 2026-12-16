public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `fleet word` = fleetWordRule(standards: false)

    public static let `fleet word of a standards package` = fleetWordRule(standards: true)
}

private func fleetWordRule(standards: Swift::Bool) -> Lint.Rule {
    Lint.Rule(
        id: "fleet word",
        default: .warning,
        controls: (standards ? fleetWordStandardsControls : []) + [
            .init(
                id: "fleet word replaced words",
                source: "extension Deque {\n  public mutating func pushBack(_ element: Element) {}\n"
                    + "  public func reserveCapacity(_ count: Int) {}\n"
                    + "  public func render(prettyPrinted: Bool) {}\n}\nenum Verdict { case allow, deny }",
                path: "Sources/Deque/Deque+push.swift",
                expectation: .findings(standards ? 3 : 5)
            ),
            .init(
                id: "fleet word the fleet's words",
                source: "extension Deque {\n  public mutating func push(_ element: Element, to position: Position) {}\n"
                    + "  public mutating func reserve(minimum count: Cardinal) {}\n"
                    + "  func render(layout: Layout, quiet: Bool) {}\n}\nenum Verdict { case allowed, forbidden }",
                path: "Sources/Deque/Deque+push.swift",
                expectation: .clean
            ),
            .init(
                id: "fleet word result builder methods",
                source: "@resultBuilder\npublic enum All {\n  public static func buildPartialBlock(first: Bool) -> Bool { first }\n"
                    + "  public static func buildPartialBlock(accumulated: Bool, next: Bool) -> Bool { accumulated && next }\n"
                    + "  public static func buildEither(second: Bool) -> Bool { second }\n}",
                path: "Sources/All/All.swift",
                expectation: .clean
            ),
            .init(
                id: "fleet word a perimeter is a length",
                source: "extension Polygon {\n  public var perimeter: Perimeter { .zero }\n}",
                path: "Sources/Polygon/Polygon.swift",
                expectation: .clean
            ),
            .init(
                id: "fleet word a rim is a boundary",
                source: "extension Polygon {\n  public var rim: Polyline { .init() }\n}",
                path: "Sources/Polygon/Polygon.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "fleet word a label without its source",
                source: "extension SQL.Table {\n  public static func insert(onConflict target: Target) {}\n}",
                path: "Sources/SQL/Insert.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "fleet word a label with its source",
                source: "extension SQL.Table {\n  // SOURCE: PostgreSQL 17, INSERT, ON CONFLICT clause\n"
                    + "  public static func insert(onConflict target: Target) {}\n}",
                path: "Sources/SQL/Insert.swift",
                expectation: .clean
            ),
            .init(
                id: "fleet word a source on the type",
                source: "// SOURCE: PostgreSQL 17, INSERT, ON CONFLICT clause\nextension SQL.Table {\n"
                    + "  public static func insert(onConflict target: Target) {}\n"
                    + "  public static func upsert(onConflict target: Target) {}\n}",
                path: "Sources/SQL/Insert.swift",
                expectation: .clean
            ),
            .init(
                id: "fleet word an empty source",
                source: "extension SQL.Table {\n  // SOURCE:\n  public static func insert(onConflict target: Target) {}\n}",
                path: "Sources/SQL/Insert.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "fleet word in tests",
                source: "func pushBack() {}",
                path: "Tests/Deque Tests/Deque Tests.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard !Lint.Scope.Target.isTest(source.path) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let visitor = FleetWordVisitor(viewMode: .sourceAccurate)
            visitor.standards = standards
            visitor.walk(source.tree)
            return Lint.Rule.Observation(
                findings: visitor.found.map { found in
                    Lint.Scope.record(
                        at: found.node,
                        in: source,
                        severity: severity,
                        identifier: "fleet word",
                        message: "[fleet word] [I10]: one thing has one word across the fleet (`rule codes words`). "
                            + "\(found.word.meaning): \(found.word.word). `\(found.name)` is the word it replaces; "
                            + "rename it, or, where an outside document fixes the word, name it on the declaration "
                            + "or its type: `// SOURCE: <document>, <section>`."
                    )
                }
                    + visitor.unsourced.map { node in
                        Lint.Scope.record(
                            at: node,
                            in: source,
                            severity: severity,
                            identifier: "fleet word",
                            message: "[fleet word] [I10]: this `// SOURCE:` names no document, so it admits no word. "
                                + "Name the document and section that fix the word, or remove the comment."
                        )
                    },
                coverage: .measured
            )
        }
    )
}

private let fleetWordStandardsControls: [Lint.Rule.Control] = [
    .init(
        id: "fleet word a standard's own value names",
        source: "extension W3C.CSS {\n  public enum TextTransform { case uppercase, lowercase }\n"
            + "  public enum TextWrap { case pretty }\n  public enum MathStyle { case compact }\n}",
        path: "Sources/W3C CSS Text/W3C.CSS.TextTransform.swift",
        expectation: .clean
    ),
    .init(
        id: "fleet word a standard's keyword outside an enum case",
        source: "extension W3C.CSS {\n  public func transform(uppercase text: Text) {}\n}",
        path: "Sources/W3C CSS Text/W3C.CSS.TextTransform.swift",
        expectation: .findings(1)
    ),
    .init(
        id: "fleet word a standard's keyword outside an enum case with its source",
        source: "extension W3C.CSS {\n  // SOURCE: CSS Text Module Level 3, 2.1 text-transform\n"
            + "  public func transform(uppercase text: Text) {}\n}",
        path: "Sources/W3C CSS Text/W3C.CSS.TextTransform.swift",
        expectation: .clean
    ),
    .init(
        id: "fleet word a standards package's members",
        source: "extension W3C.CSS {\n  public func render(prettyPrinted: Bool) {}\n}",
        path: "Sources/W3C CSS/W3C.CSS.swift",
        expectation: .findings(1)
    ),
]

private final class FleetWordVisitor: SyntaxVisitor {
    var found: [(node: Syntax, name: Swift::String, word: Lint.Word)] = []
    var unsourced: [Syntax] = []
    var standards = false
    private var sourced: [Swift::Bool] = []

    private static let members = index(\.members)
    private static let labels = index(\.labels)
    private static let cases = index(\.cases)
    private static let types = index(\.types)

    private static func index(_ names: KeyPath<Lint.Word, [Swift::String]>) -> [Swift::String: Lint.Word] {
        var index: [Swift::String: Lint.Word] = [:]
        for word in Lint.Word.fleet {
            for name in word[keyPath: names] { index[name] = word }
        }
        return index
    }

    private static let builderMethods: Swift::Set<Swift::String> = [
        "buildBlock", "buildPartialBlock", "buildExpression", "buildOptional", "buildEither", "buildArray",
        "buildLimitedAvailability", "buildFinalResult",
    ]

    private func admits(_ node: some SyntaxProtocol) -> Swift::Bool {
        let enclosing = sourced.last ?? false
        guard let source = Lint.Word.source(in: node.leadingTrivia) else { return enclosing }
        guard !source.isEmpty else {
            unsourced.append(Syntax(node))
            return enclosing
        }
        return true
    }

    private func enter(_ node: some SyntaxProtocol) -> SyntaxVisitorContinueKind {
        sourced.append(admits(node))
        return .visitChildren
    }

    override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind { enter(node) }
    override func visitPost(_ node: ExtensionDeclSyntax) { sourced.removeLast() }
    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind { enter(node) }
    override func visitPost(_ node: StructDeclSyntax) { sourced.removeLast() }
    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind { enter(node) }
    override func visitPost(_ node: EnumDeclSyntax) { sourced.removeLast() }
    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind { enter(node) }
    override func visitPost(_ node: ClassDeclSyntax) { sourced.removeLast() }
    override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind { enter(node) }
    override func visitPost(_ node: ActorDeclSyntax) { sourced.removeLast() }
    override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind { enter(node) }
    override func visitPost(_ node: ProtocolDeclSyntax) { sourced.removeLast() }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        let name = node.name.text
        guard !Self.builderMethods.contains(name), !admits(node) else { return .visitChildren }
        if let word = Self.members[name] { found.append((Syntax(node.name), name, word)) }
        let isPublic = node.modifiers.contains { $0.name.tokenKind == .keyword(.public) || $0.name.tokenKind == .keyword(.open) }
        for parameter in node.signature.parameterClause.parameters {
            let label = parameter.firstName.text
            if let word = Self.labels[label] {
                found.append((Syntax(parameter.firstName), label, word))
            } else if isPublic, label != "_", let word = Self.types[parameter.type.trimmedDescription] {
                found.append((Syntax(parameter), "\(label): \(parameter.type.trimmedDescription)", word))
            }
        }
        return .visitChildren
    }

    override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
        guard !admits(node) else { return .visitChildren }
        for binding in node.bindings {
            guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                let word = Self.members[name]
            else { continue }
            found.append((Syntax(binding.pattern), name, word))
        }
        return .visitChildren
    }

    override func visit(_ node: EnumCaseDeclSyntax) -> SyntaxVisitorContinueKind {
        guard !admits(node), !standards else { return .visitChildren }
        for element in node.elements {
            let name = element.name.text
            if let word = Self.cases[name] { found.append((Syntax(element.name), name, word)) }
        }
        return .visitChildren
    }
}
