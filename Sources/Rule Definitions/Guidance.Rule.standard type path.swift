#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `standard type path`: Self {
            let referrer = Lint.Place.Repository("w3c-referrer-policy", kind: "standard", namespaces: ["w3c"])
            let codecs = Lint.Place.Repository(
                "iso-8825",
                kind: "standard",
                namespaces: ["iso"],
                neighbours: ["iso-8824"]
            )
            let atmosphere = Lint.Place.Repository("iso-9613-1", kind: "standard", namespaces: ["iso", "iso-9613"])
            return Self(
                "standard type path",
                statement: "a standard's type path follows its package name.",
                reason: "A word nests only where the words up to it name a repository of the fleet; the words after the last "
                    + "such point join into one name. Two numbers never join: `standard name` asks for the repository between them.",
                basis: .judgement(nil),
                fix: nil,
                applies: .all([.standard, .titleTarget]),
                check: .detector(
                    sees: "the first type or extension in a file whose path starts with the standard's first name and leaves "
                        + "its path after that; an extension of a neighbouring standard's type is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "nests where no repository is",
                        at: Lint.Place("Sources/W3C Referrer Policy/W3C.Referrer.swift", in: referrer),
                        "extension W3C { public enum Referrer {} }"
                    ),
                    .passes(
                        "follows the package name",
                        at: Lint.Place("Sources/W3C Referrer Policy/W3C.ReferrerPolicy.Header.swift", in: referrer),
                        "extension W3C.ReferrerPolicy { public struct Header {} }"
                    ),
                    .passes(
                        "nests a part in its family",
                        at: Lint.Place("Sources/ISO 9613-1/ISO.9613.1.swift", in: atmosphere),
                        "extension ISO.`9613` { public enum `1` {} }"
                    ),
                    .breach(
                        "joins a part to its number",
                        at: Lint.Place("Sources/ISO 9613-1/ISO.9613-1.swift", in: atmosphere),
                        "extension ISO { public enum `9613-1` {} }"
                    ),
                    .passes(
                        "extends a type of a neighbour",
                        at: Lint.Place("Sources/ISO 8825/ISO.8824.Null.swift", in: codecs),
                        "extension ISO.`8824`.Null { static let tag = 5 }"
                    ),
                    .outside(
                        "in another target",
                        at: Lint.Place("Sources/W3C Policies/W3C.Referrer.swift", in: referrer),
                        "extension W3C { public enum Referrer {} }"
                    ),
                    .outside(
                        "outside a standard",
                        at: Lint.Place(
                            "Sources/Zebra Quagga/Zebra.swift",
                            in: Lint.Place.Repository("zebra-quagga", kind: "composition", namespaces: ["zebra"])
                        ),
                        "extension Zebra { public enum Referrer {} }"
                    ),
                ]
            )
        }
    }
#endif
