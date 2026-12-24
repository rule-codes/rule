#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `nonstandard lock` = Lint.Rule(.`nonstandard lock`, suppression: .next) { source in
            let locks = ConcurrencyStoredLocks(in: source.tree)
            let sites: [Lint.Rule.Site] =
                locks.stored.compactMap { stored in
                    switch stored.kind {
                    case .async: Lint.Rule.Site(at: stored.position)
                    case .foundation, .dispatch: Lint.Rule.Site(at: stored.position, case: "bare lock")
                    case .recursive: Lint.Rule.Site(at: stored.position, case: "recursive lock")
                    case .owning, .other: nil
                    }
                } + locks.boxes.map { Lint.Rule.Site(at: $0, case: "box") }
            return sites.sorted { $0.position < $1.position }
        }
    }
#endif
