#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `claimed path owner`: Self {
            .`claimed path owner`(package: "swift-radix", owner: "Radix", target: "Radix", layered: true, zebra: false)
        }

        public static func `claimed path owner`(package name: String, owner: String, target: String, layered: Bool, zebra: Bool) -> Self {
            let root = "/workspace/\(name)"
            let place = Lint.Place("\(root)/Sources/\(target)/Zebra.swift")
            let examples: [Example]
            if layered {
                examples = [
                    zebra
                        ? .passes("none at the claimed path", at: place, "public enum Zebra {}")
                        : .breach("none at the claimed path", at: place, "public enum Zebra {}"),
                    .passes(
                        "owns its path",
                        at: Lint.Place("\(root)/Sources/\(target)/\(owner).swift"),
                        "public enum \(owner.identifier) {}\npublic enum Zebra {}"
                    ),
                    .passes("no public declaration", at: place, "enum Zebra {}"),
                    .outside("tests", at: Lint.Place("\(root)/Tests/\(target) Tests/Zebra.swift"), "public enum Zebra {}"),
                ]
            } else {
                examples = [.outside("outside the layers", at: place, "public enum Zebra {}")]
            }
            return Self(
                "claimed path owner",
                statement: "a package owns at least one declaration, a type, a typealias or a macro, at the path its name claims, "
                    + "read whole from the first component.",
                reason: nil,
                basis: .judgement("ARCH-ONE-TYPE"),
                fix: nil,
                cases: [
                    .init(
                        "nothing at the claimed path",
                        "a package owns at least one declaration, a type, a typealias or a macro, at the path its name claims, read "
                            + "whole from the first component. `swift-ietf-rfc-3986` claims `IETF.RFC.3986`, and `‹package›` declares "
                            + "public types and none at the path it claims; declare what its name claims, or rename the package for what "
                            + "it declares."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "the public declarations of each target of a repository in a layer, reported once in the first file that has "
                        + "one; test support targets and a package with no public declaration are passed over",
                    repair: .cheap
                ),
                examples: examples
            )
        }
    }
#endif
