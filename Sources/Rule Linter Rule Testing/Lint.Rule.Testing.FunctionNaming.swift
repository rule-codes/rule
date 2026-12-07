public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `test function naming` = Lint.Rule(
        id: "test function naming",
        default: .warning,
        controls: [
            .init(
                id: "test function naming camel case",
                source: "@Test func testCreatesValue() {}",
                path: "Tests/Testing Tests/Value Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "test function naming descriptive identifier",
                source: "@Test func `creates value`() {}",
                path: "Tests/Testing Tests/Value Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "test function naming non-test function",
                source: "func testCreatesValue() {}",
                path: "Sources/Testing Support/Value.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let visitor = TestingFunctionNamingVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter
            )
            visitor.walk(source.tree)
            return visitor.matches
        },
        repair: { source in
            let rewriter = TestingFunctionNamingRewriter(taken: testingFunctionNames(in: source.tree))
            let rewritten = rewriter.visit(source.tree)
            guard rewriter.changed else { return .unchanged }
            return .edits([.rewrite(path: source.path, contents: rewritten.description)])
        }
    )
}

/// The sentence a CamelCase test name spells: `testInitCreatesEmptyBuffer` is `init creates empty buffer`. A leading
/// `test` goes, each word is lowercased but an acronym (`URL`), and underscores part words too. `nil` when nothing is
/// left.
internal func testingFunctionSentence(_ name: Swift::String) -> Swift::String? {
    var text = Swift::Substring(name)
    if text.hasPrefix("test"), let next = text.dropFirst(4).first, next.isUppercase || next == "_" {
        text = text.dropFirst(4)
    }
    var words: [Swift::String] = []
    var word = ""
    let characters = Swift::Array(text)
    for (offset, character) in characters.enumerated() {
        if character == "_" {
            if !word.isEmpty { words.append(word) }
            word = ""
            continue
        }
        if character.isUppercase, let last = word.last {
            let nextIsLower = offset + 1 < characters.count && characters[offset + 1].isLowercase
            if !last.isUppercase || nextIsLower {
                words.append(word)
                word = ""
            }
        }
        word.append(character)
    }
    if !word.isEmpty { words.append(word) }
    let sentence = words.map { word in
        word.count > 1 && word.allSatisfy({ $0.isUppercase || $0.isNumber }) ? word : word.lowercased()
    }
    return sentence.isEmpty ? nil : sentence.joined(separator: " ")
}

/// The names of the functions `tree` declares, as written, without backticks.
internal func testingFunctionNames(in tree: SourceFileSyntax) -> Swift::Set<Swift::String> {
    final class Collector: SyntaxVisitor {
        var names: Swift::Set<Swift::String> = []
        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
            names.insert(Lint.Syntax.Identifier.unescaped(node.name.text))
            return .visitChildren
        }
    }
    let collector = Collector(viewMode: .sourceAccurate)
    collector.walk(tree)
    return collector.names
}

/// Each reported `@Test` function renamed to the sentence its name spells, unless the file has a function of that name.
internal final class TestingFunctionNamingRewriter: SyntaxRewriter {
    var taken: Swift::Set<Swift::String>
    var changed: Swift::Bool = false

    init(taken: Swift::Set<Swift::String>) {
        self.taken = taken
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionDeclSyntax) -> DeclSyntax {
        let visited = super.visit(node)
        guard let function = visited.as(FunctionDeclSyntax.self),
            functionNamingHasTestAttribute(function.attributes),
            testingFunctionNamingReported(function),
            let sentence = testingFunctionSentence(function.name.text),
            !taken.contains(sentence)
        else { return visited }
        taken.insert(sentence)
        changed = true
        return DeclSyntax(
            function.with(
                \.name,
                .identifier("`\(sentence)`", leadingTrivia: function.name.leadingTrivia, trailingTrivia: function.name.trailingTrivia)
            )
        )
    }
}

/// Whether the `@Test` function's name is CamelCase without backticks, which the rule reports.
internal func testingFunctionNamingReported(_ node: FunctionDeclSyntax) -> Swift::Bool {
    !node.name.trimmedDescription.hasPrefix("`") && node.name.text.dropFirst().contains(where: { $0.isUppercase })
}

@usableFromInline
internal let testingFunctionNamingMessage: Swift::String =
    "[test function naming] [SWIFT-TEST-005]: `@Test` function name is "
    + "CamelCase (internal uppercase letters). CamelCase names are the "
    + "legacy XCTest pattern (`testInitCreatesEmptyBuffer`) and don't read "
    + "as documentation in test reports. "
    + "**Acceptable forms**: "
    + "(a) backticked descriptive multi-word — `\\`construction from UInt\\``, "
    + "`\\`init creates empty buffer\\`` (preferred when the test scenario "
    + "has compound subject); "
    + "(b) backticked single-word — `\\`comparison\\``, `\\`equality\\`` (used "
    + "when the test subject is itself a single concept AND backticks add "
    + "documentation framing); "
    + "(c) plain single-word identifier — `comparison`, `equality` (when "
    + "backticks add no value because the identifier is already a valid "
    + "Swift name without whitespace/special-char/keyword conflict). "
    + "Rule fires ONLY on CamelCase non-backticked names; both backticked "
    + "forms and plain non-CamelCase identifiers pass."

private func functionNamingHasTestAttribute(_ attributes: AttributeListSyntax) -> Swift::Bool {
    testingHasAttribute(attributes, named: "Test")
}

internal final class TestingFunctionNamingVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    var matches: [Diagnostic.Record] = []

    init(source: Source.File, severity: Diagnostic.Severity, converter: SourceLocationConverter) {
        self.source = source
        self.severity = severity
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        guard functionNamingHasTestAttribute(node.attributes) else { return .visitChildren }
        if testingFunctionNamingReported(node) {
            let location = converter.location(for: node.name.positionAfterSkippingLeadingTrivia)
            matches.append(
                Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.name.id,
                        filePath: source.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "test function naming",
                    message: testingFunctionNamingMessage
                )
            )
        }
        return .visitChildren
    }
}
