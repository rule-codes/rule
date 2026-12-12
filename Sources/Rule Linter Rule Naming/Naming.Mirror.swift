internal import SwiftSyntax

extension Naming {
    internal enum Mirror {}
}

extension Naming.Mirror {
    internal static let modules: Swift::Set<Swift::String> = [
        "Android", "Bionic", "CRT", "Darwin", "Glibc", "Musl", "WASILibc", "WinSDK", "ucrt",
    ]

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

    internal static func spelling(_ token: TokenSyntax) -> Swift::String {
        token.text.filter { $0 != "`" }
    }
}
