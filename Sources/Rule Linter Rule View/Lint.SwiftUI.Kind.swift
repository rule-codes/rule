public import Lint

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
    }
}
