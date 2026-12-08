package import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint {

    package enum Feature {}
}

extension Lint.Feature {

    package static let suffix: Swift::String = " Feature"

    package static let scope: Swift::String =
        "inside `@Feature` types, extensions of them, and every file of a target whose name ends "
        + "in ` Feature`"

    package static let reach: Swift::String = "in every source file of the app, adapters included (tests are exempt)"

    package static func observe(
        _ kind: Kind,
        identifier: Swift::String,
        citation: Swift::String? = nil,
        message: Swift::String,
        reach: Reach = .feature
    ) -> @Sendable (borrowing Lint.Source.Parsed, Diagnostic.Severity) -> Lint.Rule.Observation {
        Lint.Rule.measured { source, severity in
            let everywhere = reach == .app && !Self.isTest(source.path.underlying)
            let visitor = Visitor(
                index: Lint.Scope.Index.of(source),
                target: everywhere || (reach == .feature && Lint.Scope.Target.named(source.path, suffix: suffix)),
                computed: kind == .changeOfComputed ? Lint.Feature.Computed.names(source) : []
            )
            visitor.walk(source.tree)
            return visitor.hits.filter { $0.kind == kind }.map { hit in
                Lint.Scope.record(
                    at: hit.node,
                    in: source,
                    severity: severity,
                    identifier: identifier,
                    message: "\(head(identifier, citation)): \(hit.detail). \(message)"
                )
            }
        }
    }

    static func isTest(_ path: Swift::String) -> Swift::Bool {
        path.hasPrefix("Tests/") || path.contains("/Tests/")
    }
}

extension Lint.Feature {

    /// A finding's head: the rule's id in brackets, then each id of the architecture the rule enforces, in brackets.
    package static func head(_ identifier: Swift::String, _ citation: Swift::String?) -> Swift::String {
        (["[\(identifier)]"] + (citation?.split(separator: " ").map { "[\($0)]" } ?? [])).joined(separator: " ")
    }
}
