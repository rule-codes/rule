#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Seam {

        internal enum Host {}
    }

    extension Lint.Seam.Host {

        static let compositions: Swift::Set<Swift::String> = [
            "Host", "Assembly", "Composition", "Command", "Error", "Failure",
        ]

        static let failures: Swift::Set<Swift::String> = ["Error", "Swift.Error"]

        static let commands: Swift::Set<Swift::String> = ["ParsableCommand", "AsyncParsableCommand"]

        static let statements: [Swift::String] = [
            "SELECT ", "INSERT INTO ", "UPDATE ", "DELETE FROM ", "CREATE TABLE ", "CREATE INDEX ", "CREATE SCHEMA ",
            "ALTER TABLE ", "DROP TABLE ",
        ]

        static let parsers: Swift::Set<Swift::String> = ["JSONDecoder", "JSONSerialization", "PropertyListDecoder", "XMLParser"]

        static func holds(_ path: Lint.Source.Path) -> Swift::Bool {
            guard !Lint.Scope.Target.isTest(path), let target = Lint.Scope.Target.name(of: path) else { return false }
            return target.split(separator: " ").last == "Host"
        }

        static func observation(
            of source: borrowing Lint.Source.Parsed,
            severity: Diagnostic.Severity,
            identifier: Swift::String
        ) -> Lint.Rule.Observation {
            guard holds(source.path) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let definition = Guidance.Rule<Lint.Place>.`host boundary`
            let records = Visitor(in: source.tree).found.map { found in
                Lint.Scope.record(
                    at: found.node,
                    in: source,
                    severity: severity,
                    identifier: identifier,
                    message: definition.message(case: found.name, found.values)
                )
            }
            return Lint.Rule.Observation(findings: records, coverage: .measured)
        }
    }
#endif
