#if Command
    public import Lint_Place

    extension Lint.SwiftUI {

        public enum Kind: Sendable, Hashable {
            case withAnimation
            case animationModifier
            case unanimatedSend
            case unanimatedBinding
            case collectionReread
            case toolbarIdentity
            case stateIdentity
            case toolbarHidden
            case viewState
            case viewLogic
            case toolbarCondition
            case toolbarItemStyle
            case toolbarSymbol
            case animationCurve
            case viewBorder
            case rowIdentity
        }
    }
#endif
