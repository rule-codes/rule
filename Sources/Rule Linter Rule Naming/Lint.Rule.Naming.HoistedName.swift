public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// A hoisted name, one that begins with two underscores, joins its words: `__BufferPosition`, not
    /// `__Buffer_Position`. The two underscores already say that the name stands for a nested one
    /// (`Buffer.Position`); a further underscore gives the same thing a second spelling.
    public static let `hoisted name underscore` = Lint.Rule(
        id: "hoisted name underscore",
        default: .warning,
        controls: [
            .init(
                id: "hoisted name underscore inside",
                source: "public protocol __Magnitude_Scalar {}",
                path: "Sources/Hoisted Core/Scalar.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "hoisted name underscore joined",
                source: "public protocol __MagnitudeScalar {}\npublic struct __BufferPosition {}",
                path: "Sources/Hoisted Core/Joined.swift",
                expectation: .clean
            ),
            .init(
                id: "hoisted name underscore not hoisted",
                source: "struct _Storage_Box {}\nlet __value_cache = 0",
                path: "Sources/Hoisted Core/Other.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let visitor = HoistedNameVisitor(source: source.file, severity: severity, converter: source.converter)
            visitor.walk(source.tree)
            return visitor.matches
        }
    )
}

internal final class HoistedNameVisitor: SyntaxVisitor {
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

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind { check(node.name) }
    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind { check(node.name) }
    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind { check(node.name) }
    override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind { check(node.name) }
    override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind { check(node.name) }
    override func visit(_ node: TypeAliasDeclSyntax) -> SyntaxVisitorContinueKind { check(node.name) }

    private func check(_ name: TokenSyntax) -> SyntaxVisitorContinueKind {
        let text = name.text
        guard text.hasPrefix("__"), text.dropFirst(2).contains("_") else { return .visitChildren }
        let joined = "__" + text.dropFirst(2).split(separator: "_").joined()
        let location = converter.location(for: name.positionAfterSkippingLeadingTrivia)
        matches.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: "hoisted name underscore",
                message: "[hoisted name underscore]: the hoisted name `\(text)` has an underscore after its two leading "
                    + "ones. A hoisted name joins its words: `\(joined)`."
            )
        )
        return .visitChildren
    }
}
