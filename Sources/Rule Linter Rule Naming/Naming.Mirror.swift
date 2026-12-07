internal import SwiftSyntax

extension Naming {
    /// The declarations of a file that mirror a foreign C interface: each takes its name from a C declaration that
    /// it uses itself. `public static let EXDEV = Self.posix(Darwin.EXDEV)` mirrors `EXDEV` of the C library, and
    /// `public typealias DWORD = WinSDK.DWORD` mirrors `DWORD` of Win32: their names keep the C interface's
    /// spelling.
    ///
    /// A declaration mirrors when its name, as written, is the name of a reference in its own initializer, body,
    /// accessors, signature, aliased type, inheritance clause or members, and that reference is qualified by a
    /// platform C module (`Darwin.EXDEV`, `WinSDK.DWORD`). The reference must be qualified: inside a declaration,
    /// its own name unqualified is the declaration itself, so a mirror names its C original through the module. A
    /// package's own C target does not count: its shims are the package's own words.
    internal enum Mirror {}
}

extension Naming.Mirror {
    /// The modules through which Swift imports a platform's C interface.
    internal static let modules: Swift::Set<Swift::String> = [
        "Android", "Bionic", "CRT", "Darwin", "Glibc", "Musl", "WASILibc", "WinSDK", "ucrt",
    ]

    /// The part of each mirroring declaration that its naming findings point into: from its first token to its
    /// body, member block or accessors, which hold declarations of their own.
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

    /// The name a declaration declares, without backticks.
    internal static func spelling(_ token: TokenSyntax) -> Swift::String {
        token.text.filter { $0 != "`" }
    }
}
