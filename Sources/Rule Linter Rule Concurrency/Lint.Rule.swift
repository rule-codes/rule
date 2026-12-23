#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `lock without reason` = Lint.Rule(.`lock without reason`, suppression: .next) { source in
            let locks = ConcurrencyStoredLocks(in: source.tree, local: true)
            let lines = concurrencyLines(source.tree)
            return locks.stored.compactMap { stored in
                let line = source.converter.location(for: stored.position).line
                guard !concurrencyStatesSafety(above: line, in: lines) else { return nil }
                return Lint.Rule.Site(at: stored.position)
            }
        }
    }
#endif
