public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint {

    public enum SwiftUI {}
}

extension Lint.SwiftUI {

    public static let scope: Swift::String =
        "in types conforming to `View`, `ViewModifier` or a SwiftUI style protocol and in extensions of them "
        + "(types conforming to `UIViewRepresentable` or `NSViewRepresentable`, and their `Coordinator`, are "
        + "exempt)"

    public static func observe(
        _ kind: Kind,
        identifier: Swift::String,
        citation: Swift::String? = nil,
        statement: Swift::String? = nil,
        message: Swift::String
    ) -> @Sendable (borrowing Lint.Source.Parsed, Diagnostic.Severity) -> Lint.Rule.Observation {
        Lint.Rule.measured { source, severity in
            let visitor = Visitor(index: Lint.Scope.Index.of(source))
            visitor.walk(source.tree)
            return visitor.hits.filter { $0.kind == kind }.map { hit in
                Lint.Scope.record(
                    at: hit.node,
                    in: source,
                    severity: severity,
                    identifier: identifier,
                    message: "\(head(identifier, citation)): " + (statement.map { "\($0) Here: " } ?? "") + "\(hit.detail). \(message)"
                )
            }
        }
    }
}

extension Lint.SwiftUI {

    package static func head(_ identifier: Swift::String, _ citation: Swift::String?) -> Swift::String {
        (["[\(identifier)]"] + (citation?.split(separator: " ").map { "[\($0)]" } ?? [])).joined(separator: " ")
    }
}
