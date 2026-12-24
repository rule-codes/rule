#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `existential parameter`: Self {
            Self(
                "existential parameter",
                statement: "a parameter typed `any P` boxes its argument and erases its type; take `some P` or a generic parameter instead.",
                reason: "`any Error` is admitted, and so are signatures the language or a protocol fixes: an `isolated` actor "
                    + "parameter, `init(from: any Decoder)` and `encode(to: any Encoder)` of a Codable type, "
                    + "`createBuildCommands(context:target: any Target)` of a `BuildToolPlugin`, `defaultVisit(_: any Markup)` of a "
                    + "`MarkupVisitor`, an Objective-C protocol of Apple's frameworks (`any MTLTexture`), whose value is a class reference "
                    + "and is not boxed, and a key path `any WritableKeyPath<Root, V> & Sendable`: key path types do not conform to "
                    + "`Sendable`, so a generic or `some` refuses a key path literal, which is inferred `Sendable` only against the "
                    + "existential. So is a parameter pack of existentials whose primary associated types name both one type and "
                    + "`each` of a pack (`repeat any Loading<Record, each Value>`): the generic form needs a same-type requirement "
                    + "between a pack and a concrete type, which the compiler does not support yet.",
                basis: .judgement("SOURCE-EXISTENTIAL-PARAMETER"),
                fix: nil,
                cases: [
                    .init(
                        "nested",
                        "`any P` inside a parameter's type (for example `[any P]`) boxes each element. If the elements share one "
                            + "concrete type, take `[some P]` or a generic `[T]`. If they must differ, `some P` cannot express that: take a "
                            + "parameter pack (`repeat each T` with `T: P`) or an enum of the concrete cases. `any Error` is admitted."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "each `any` type written in the type of a parameter in `Sources/`; `any Error`, a function type and the "
                        + "signatures the message names are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "any protocol",
                        at: "Sources/Idiom Consumer/Render.swift",
                        "func render(_ view: any View) {}"
                    ),
                    .passes(
                        "generic",
                        at: "Sources/Idiom Consumer/Render.swift",
                        "func render(_ view: some View) {}"
                    ),
                    .passes(
                        "any error",
                        at: "Sources/Idiom Consumer/Report.swift",
                        "func report(_ error: any Error) {}"
                    ),
                    .passes(
                        "encodable witness",
                        at: "Sources/Idiom Consumer/Box.swift",
                        "extension Box: Encodable { func encode(to encoder: any Encoder) throws {} }"
                    ),
                    .passes(
                        "decodable witness",
                        at: "Sources/Idiom Consumer/Box.swift",
                        "extension Box: Decodable { init(from decoder: any Decoder) throws {} }"
                    ),
                    .breach(
                        "encoder outside witness",
                        at: "Sources/Idiom Consumer/Log.swift",
                        "func log(_ encoder: any Encoder) {}"
                    ),
                    .passes(
                        "decodable witness of a conformance in another file",
                        at: Lint.Place(
                            "Sources/Idiom Consumer/Box+Decodable.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Idiom Consumer/Box.swift": "public struct Box: Decodable {}"
                            ])
                        ),
                        "extension Box { public init(from decoder: any Decoder) throws {} }"
                    ),
                    .passes(
                        "build tool plugin witness",
                        at: "Sources/Idiom Stamp/Stamp.swift",
                        "struct Stamp: BuildToolPlugin {}\n"
                            + "extension Stamp { func createBuildCommands(context: PluginContext, target: any Target) throws -> "
                            + "[Command] { [] } }"
                    ),
                    .breach(
                        "target outside a build tool plugin",
                        at: "Sources/Idiom Consumer/Stamp.swift",
                        "struct Stamp {}\n"
                            + "extension Stamp { func createBuildCommands(context: PluginContext, target: any Target) throws -> "
                            + "[Command] { [] } }"
                    ),
                    .passes(
                        "markup visitor witness",
                        at: "Sources/Idiom Consumer/Converter.swift",
                        "struct Converter: MarkupVisitor {}\n"
                            + "extension Converter { mutating func defaultVisit(_ markup: any Markup) -> Result { .init() } }"
                    ),
                    .breach(
                        "markup outside a markup visitor",
                        at: "Sources/Idiom Consumer/Converter.swift",
                        "struct Converter {}\n"
                            + "extension Converter { mutating func defaultVisit(_ markup: any Markup) -> Result { .init() } }"
                    ),
                    .passes(
                        "isolation",
                        at: "Sources/Idiom Consumer/Run.swift",
                        "func run(isolation: isolated (any Actor)? = #isolation) async {}\n"
                            + "func next(on actor: isolated any Actor) async {}"
                    ),
                    .passes(
                        "objective-c protocol",
                        at: "Sources/Idiom Consumer/Encode.swift",
                        "func encode(into buffer: any MTLCommandBuffer, layer: any CAMetalDrawable) {}"
                    ),
                    .passes(
                        "core image protocol",
                        at: "Sources/Idiom Consumer/Kernel.swift",
                        "func process(with inputs: [any CIImageProcessorInput], output: any CIImageProcessorOutput) {}"
                    ),
                    .passes(
                        "sendable key path",
                        at: "Sources/Idiom Consumer/Flag.swift",
                        "init(_ keyPath: any WritableKeyPath<Root, Bool> & Sendable, read: any Swift.KeyPath<Root, Int> & Sendable) {}"
                    ),
                    .passes(
                        "pack pinned to one type",
                        at: "Sources/Idiom Consumer/Loaded.swift",
                        "init<Record, each Value>(_ parts: repeat any Loading<Record, each Value>) {}"
                    ),
                    .breach(
                        "pack of packs only",
                        at: "Sources/Idiom Consumer/Loaded.swift",
                        "init<each Value>(_ parts: repeat any Loading<each Value>) {}"
                    ),
                    .breach(
                        "key path without sendable",
                        at: "Sources/Idiom Consumer/Flag.swift",
                        "init(_ keyPath: any WritableKeyPath<Root, Bool>) {}"
                    ),
                    .passes(
                        "test",
                        at: "Tests/Idiom Consumer Tests/Render.swift",
                        "func render(_ view: any View) {}"
                    ),
                ]
            )
        }
    }
#endif
