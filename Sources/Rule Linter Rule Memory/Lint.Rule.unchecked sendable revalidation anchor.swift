#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions

    extension Lint.Rule {
        public static let `unchecked sendable revalidation anchor` = Lint.Rule(.`unchecked sendable revalidation anchor`) { source in
            MemoryUncheckedSendableRevalidationAnchorVisitor.found(in: source.tree)
        }
    }
#endif
