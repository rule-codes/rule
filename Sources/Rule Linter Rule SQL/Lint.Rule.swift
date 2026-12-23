#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `sql edge` = Lint.Rule(.`sql edge`) { Lint.SQL.Edge.sites(in: $0) }

        public static let `sql fragment` = Lint.Rule(.`sql fragment`) { Lint.SQL.Fragment.sites(in: $0) }

        public static func `sql registry`(exceptions: Lint.SQL.Exceptions) -> Lint.Rule {
            Lint.Rule(.`sql registry`) { Lint.SQL.Registry(exceptions: exceptions).sites(in: $0) }
        }

        public static let `store by hand` = Lint.Rule(.`store by hand`) { Lint.SQL.Store.sites(in: $0) }

        public static let `statement import` = Lint.Rule(.`statement import`) { source in
            Lint.SQL.Edge.Visitor(in: source.tree).executions.map { call in
                Site(call, found: "`\(Lint.SQL.Edge.spelling(of: call))` runs a statement in a file that imports no SQL module.")
            }
        }
    }
#endif
