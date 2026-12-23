#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `carrier column bound`: Self {
            Self(
                "carrier column bound",
                statement: "this tower carrier binds its column parameter S to a capability protocol "
                    + "(Store/Buffer/Storage.Protocol) ON THE TYPE.",
                reason: "Per [DS-025] the carrier is always __X<S: ~Copyable>; capability bounds belong on the capability "
                    + "EXTENSIONS (extension __X where S: Store.`Protocol` & Buffer.`Protocol`), never on the carrier — "
                    + "that is composition, not refinement. Move the bound off the type declaration onto the conditional "
                    + "extensions that need the seam. (Inherited cross-package bounds and predicate parts (b)-(e) stay "
                    + "enforced by Scripts/adt-decoupling-classify.py.)",
                basis: .judgement("DS-026"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a public tower carrier struct whose parameter `S` is bound on the type to a `Store`, `Buffer` or "
                        + "`Storage` protocol; bounds on extensions are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "inline composition",
                        at: "Controls/CarrierColumnBound.swift",
                        """
                        public struct __Array<S: Store.`Protocol` & Buffer.`Protocol` & ~Copyable>: ~Copyable {
                            var storage: S
                        }
                        """
                    ),
                    .passes(
                        "on the capability extension",
                        at: "Controls/CarrierColumnBoundExtension.swift",
                        """
                        public struct __Array<S: ~Copyable>: ~Copyable {
                            var storage: S
                        }

                        extension __Array where S: Store.`Protocol` & Buffer.`Protocol` & ~Copyable {}
                        """
                    ),
                ]
            )
        }
    }
#endif
