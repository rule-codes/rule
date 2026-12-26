#if Command
    internal import Git
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule
    internal import Rule_Definitions
    internal import SwiftSyntax
    internal import Lint_Rule_Package

    extension Lint.Rule {
        public static let `foreign package` = Lint.Rule.`foreign package`(applies: true, exceptions: Manifest.Foreign.exceptions)

        public static let `foreign package outside the organization` = Lint.Rule.`foreign package`(applies: false, exceptions: [])

        package static func `foreign package`(exceptions: [Manifest.Foreign.Exception]) -> Lint.Rule {
            Lint.Rule.`foreign package`(applies: true, exceptions: exceptions)
        }

        private static func `foreign package`(applies: Swift::Bool, exceptions: [Manifest.Foreign.Exception]) -> Lint.Rule {
            Lint.Rule(.`foreign package`(judged: applies), default: .error) { source in
                guard applies,
                    isPackageManifest(source)
                else { return nil }
                let excepted = Swift::Set(exceptions.map(\.dependency))
                return Lint.Syntax.collect(
                    FunctionCallExprSyntax.self,
                    in: source.tree,
                    where: { manifestForeignPackageIsForeign($0, excepted: excepted) }
                ).map { Lint.Rule.Site($0) }
            }
        }
    }

    internal func manifestForeignPackageOwner(_ url: Git.Remote.Location) -> Swift::String? {
        Manifest.Foreign.coordinate(url).flatMap { $0.split(separator: "/").first.map(Swift::String.init) }
    }

    internal func manifestForeignPackageAdmits(_ url: Git.Remote.Location, excepted: Swift::Set<Swift::String>) -> Swift::Bool {
        guard let coordinate = Manifest.Foreign.coordinate(url) else { return false }
        return manifestForeignPackageOwner(url) == Rule.organization
            || Manifest.Foreign.admitted.contains(coordinate)
            || excepted.contains(coordinate)
    }

    private func manifestForeignPackageIsForeign(_ node: FunctionCallExprSyntax, excepted: Swift::Set<Swift::String>) -> Swift::Bool {
        guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
            member.declName.baseName.text == "package",
            let argument = node.arguments.first(where: { $0.label?.text == "url" }),
            let literal = argument.expression.as(StringLiteralExprSyntax.self),
            let content = literal.content
        else { return false }
        guard let url = Git.Remote.Location(rawValue: content) else { return true }
        return !manifestForeignPackageAdmits(url, excepted: excepted)
    }
#endif
