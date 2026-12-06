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
}
