internal import SwiftSyntax

extension Naming {
    /// The declarations of a file marked `@available(*, deprecated, …)`: an old name kept for its users, which only
    /// `forwarder` reports. Each span is the whole declaration, attributes, body and members included.
    internal enum Deprecated {}
}

extension Naming.Deprecated {
    internal static func spans(
        in tree: SourceFileSyntax,
        converter: SourceLocationConverter
    ) -> [(start: SourceLocation, end: SourceLocation)] {
        let finder = Finder(viewMode: .sourceAccurate)
        finder.walk(tree)
        return finder.spans.map { span in
            (converter.location(for: span.lowerBound), converter.location(for: span.upperBound))
        }
    }

    /// Whether `attributes` hold `@available(*, deprecated, …)`.
    internal static func marks(_ attributes: AttributeListSyntax) -> Swift::Bool {
        attributes.contains { element in
            guard case .attribute(let attribute) = element,
                attribute.attributeName.trimmedDescription == "available",
                case .availability(let arguments)? = attribute.arguments
            else { return false }
            let tokens = arguments.map { $0.argument.trimmedDescription }
            return tokens.first == "*" && tokens.dropFirst().contains("deprecated")
        }
    }

    internal final class Finder: SyntaxVisitor {
        var spans: [Range<AbsolutePosition>] = []

        private func check(_ node: some WithAttributesSyntax) -> SyntaxVisitorContinueKind {
            guard Naming.Deprecated.marks(node.attributes) else { return .visitChildren }
            spans.append(node.positionAfterSkippingLeadingTrivia..<node.endPositionBeforeTrailingTrivia)
            return .skipChildren
        }

        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: DeinitializerDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: SubscriptDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: TypeAliasDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: AssociatedTypeDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: EnumCaseDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }

        override func visit(_ node: MacroDeclSyntax) -> SyntaxVisitorContinueKind { check(node) }
    }
}
