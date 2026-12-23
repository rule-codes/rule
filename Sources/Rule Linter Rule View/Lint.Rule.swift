#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {

        public static let `with animation` = Lint.Rule(.`with animation`) { source in
            Lint.SwiftUI.sites(.withAnimation, in: source, case: "other than a send")
        }

        public static let `animation modifier` = Lint.Rule(.`animation modifier`) { source in
            Lint.SwiftUI.sites(.animationModifier, in: source, case: "modifier")
        }

        public static let `state identity` = Lint.Rule(.`state identity`) { source in
            Lint.SwiftUI.sites(.stateIdentity, in: source, case: "state")
        }

        public static let `view state` = Lint.Rule(.`view state`) { source in
            let modifiers = Lint.SwiftUI.Hover.modifiers.sorted().joined(separator: "`, `")
            return Lint.SwiftUI.hits(.viewState, in: source)
                .filter { !Lint.SwiftUI.Hover.allows($0.node) }
                .map { hit in
                    Lint.Rule.Site(hit.node, case: "held", ["detail": hit.detail, "modifiers": modifiers])
                }
        }

        public static let `view logic` = Lint.Rule(.`view logic`) { source in
            Lint.SwiftUI.sites(.viewLogic, in: source, case: "computed")
        }

        public static let `unanimated send` = Lint.Rule(.`unanimated send`) { source in
            Lint.SwiftUI.sites(.unanimatedSend, in: source, case: "send")
        }

        public static let `unanimated binding` = Lint.Rule(.`unanimated binding`) { source in
            Lint.SwiftUI.sites(.unanimatedBinding, in: source, case: "binding")
        }

        public static let `collection reread` = Lint.Rule(.`collection reread`) { source in
            Lint.SwiftUI.sites(.collectionReread, in: source, case: "reread")
        }

        public static let `toolbar identity` = Lint.Rule(.`toolbar identity`) { source in
            Lint.SwiftUI.sites(.toolbarIdentity, in: source, case: "identity")
        }
    }

    extension Lint.Rule {

        public static let `toolbar hidden` = Lint.Rule(.`toolbar hidden`) { source in
            Lint.SwiftUI.sites(.toolbarHidden, in: source, case: "hidden")
        }
    }

    extension Lint.Rule {
        public static let `toolbar condition` = Lint.Rule(.`toolbar condition`) { source in
            Lint.SwiftUI.sites(.toolbarCondition, in: source)
        }

        public static let `toolbar item style` = Lint.Rule(.`toolbar item style`) { source in
            Lint.SwiftUI.sites(.toolbarItemStyle, in: source)
        }

        public static let `toolbar symbol` = Lint.Rule(.`toolbar symbol`) { source in
            Lint.SwiftUI.sites(.toolbarSymbol, in: source)
        }

        public static let `animation curve` = Lint.Rule(.`animation curve`) { source in
            Lint.SwiftUI.sites(.animationCurve, in: source)
        }

        public static let `view border` = Lint.Rule(.`view border`) { source in
            Lint.SwiftUI.sites(.viewBorder, in: source)
        }

        public static let `row identity` = Lint.Rule(.`row identity`) { source in
            Lint.SwiftUI.sites(.rowIdentity, in: source)
        }
    }
#endif
