#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `top level type owner`: Self {
            .`top level type owner`(package: "swift-radix", owner: "Radix", target: "Radix", layered: true)
        }

        public static func `top level type owner`(package name: String, owner: String, target: String, layered: Bool) -> Self {
            let root = "/workspace/\(name)"
            let owned: Path::Path = "\(root)/Sources/\(target)/\(owner).swift"
            let zebra: Path::Path = "\(root)/Sources/\(target)/Zebra.swift"
            let type = owner.identifier
            let able = "\(owner)able".identifier
            let examples: [Example]
            if layered {
                examples = [
                    .breach("second type", at: Lint.Place(owned), "public struct \(type) {}\npublic struct Zebra {}"),
                    .passes("own type", at: Lint.Place(owned), "public enum \(type) {}"),
                    .breach(
                        "unrelated gerund protocol",
                        at: Lint.Place("\(root)/Sources/\(target)/Zebraable.swift"),
                        "public protocol Zebraable {}"
                    ),
                    .breach("conditional declaration", at: Lint.Place(zebra), "#if Algebra\npublic struct Zebra {}\n#endif"),
                    .breach("typealias at another path", at: Lint.Place(zebra), "public typealias Zebra = Swift::Int"),
                    .passes("typealias of its own type", at: Lint.Place(owned), "public enum \(type) {}\npublic typealias Zebra = \(type)"),
                    .passes(
                        "typealias of its own able protocol",
                        at: Lint.Place(owned),
                        "public enum \(type) { public protocol `Protocol` {} }\n" + "public typealias \(able) = \(type).`Protocol`"
                    ),
                    .breach(
                        "typealias of its own protocol by another name",
                        at: Lint.Place(owned),
                        "public enum \(type) { public protocol `Protocol` {} }\n" + "public typealias Zebraable = \(type).`Protocol`"
                    ),
                    .passes("internal type", at: Lint.Place(zebra), "struct Zebra {}"),
                    .outside(
                        "test support target",
                        at: Lint.Place("\(root)/Sources/\(target) Test Support/Zebra.swift"),
                        "public struct Zebra {}"
                    ),
                    .outside("macro target", at: Lint.Place("\(root)/Sources/\(target) Macro Core/Zebra.swift"), "public struct Zebra {}"),
                    .breach("macro near miss", at: Lint.Place("\(root)/Sources/\(target) Macroscopic/Zebra.swift"), "public struct Zebra {}"),
                    .outside("tests", at: Lint.Place("\(root)/Tests/\(target) Tests/Zebra.swift"), "public struct Zebra {}"),
                    .outside("bare filename", at: "Zebra.swift", "public struct Zebra {}"),
                ]
            } else {
                examples = [
                    .outside("outside the layers", at: Lint.Place(owned), "public enum \(type) {}\npublic enum Zebra {}")
                ]
            }
            return Self(
                "top level type owner",
                statement: "a public top-level type `X` is declared only in `swift-x`, and an authority's namespace only in the package "
                    + "named for the authority: `swift-x`, `x-publications` or `x-api`.",
                reason: "A top-level type that the package is not named for belongs to its own repository and is declared nowhere else.",
                basis: .judgement("ARCH-ONE-TYPE"),
                fix: nil,
                cases: [
                    .init(
                        "not named for the package",
                        "a public top-level type `X` is declared only in `swift-x`, and an authority's namespace only in the package "
                            + "named for the authority: `swift-x`, `x-publications` or `x-api`. `‹package›` declares the top-level type `‹name›`, which it is not named for, so a "
                            + "top-level `‹name›` belongs to its own repository and is declared nowhere else; nest it under the package's "
                            + "type, or move it out. `_`-prefixed declarations, a typealias of the package's own type, nested `Protocol`s "
                            + "and the type's gerund or `-able` protocol are allowed beside it."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "each public top-level type and typealias in a target under Sources/ of a repository in a layer that the package "
                        + "is not named for; test support and macro targets are passed over",
                    repair: .cheap
                ),
                examples: examples
            )
        }
    }
#endif
