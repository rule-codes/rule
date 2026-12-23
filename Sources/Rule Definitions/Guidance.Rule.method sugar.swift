#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `method sugar`: Self {
            Self(
                "method sugar",
                statement: "The core's implementation is extension initializers (one semantic type into another) and static functions; a "
                    + "computed property is exactly `.init(self…)`, a transformation, never `Self.f(self)`; a method is sugar, a single "
                    + "call passing `self`: `Self.f(self, …)`, `Self.f(&self, …)`, `.init(self)`.",
                reason: "Where code does not fit, decompose it. Shells (Feature, SwiftUI, the composition target, tests and hosts) write "
                    + "methods freely. Exempt: actors, protocol requirements and their witnesses, `override`, `@objc`, coordinators.",
                basis: .judgement(nil),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "methods and computed properties of types in core targets whose body is more than one call passing `self`; "
                        + "shells, actors, protocols, witnesses, statement builders and `override` and `@objc` members are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "logic in a method",
                        at: "Sources/Core/Sample.swift",
                        "struct Sample { let value: Int\n  func doubled() -> Int { value * 2 }\n}"
                    ),
                    .breach(
                        "logic in a computed property",
                        at: "Sources/Core/Sample.swift",
                        "extension Sample {\n  var doubled: Int { value * 2 }\n  var stored: Int = 0\n  var observed: Int = 0 { didSet {} }\n}"
                    ),
                    .passes(
                        "forwarding",
                        at: "Sources/Core/Sample.swift",
                        "extension Sample {\n  static func doubled(_ sample: Self) -> Int { sample.value * 2 }\n"
                            + "  func doubled() -> Int { Self.doubled(self) }\n"
                            + "  mutating func reset() { Self.reset(&self) }\n"
                            + "  func scaled(by factor: Int) throws -> Int { try Sample.scaled(self, by: factor) }\n"
                            + "  var label: Label { .init(self) }\n"
                            + "  var text: String { String(describing: self) }\n"
                            + "  var other: Other { return Other(self) }\n"
                            + "  var crashes: Crashes {\n    get { self[Crashes.Dependency.self] }\n    set { self[Crashes.Dependency.self] = "
                            + "newValue }\n  }\n}"
                    ),
                    .breach(
                        "computed property forwarding to a static",
                        at: "Sources/Core/Sample.swift",
                        count: 2,
                        "extension Sample {\n  var doubled: Int { Self.doubled(self) }\n"
                            + "  var scaled: Int { Sample.scaled(self, by: 2) }\n"
                            + "  var label: Label { .init(self) }\n"
                            + "  var other: Other { Other.init(self, by: 2) }\n}"
                    ),
                    .breach(
                        "forwarding without self",
                        at: "Sources/Core/Sample.swift",
                        count: 2,
                        "extension Sample {\n  func doubled() -> Int { Self.doubled(value) }\n  var label: Label { .init() }\n}"
                    ),
                    .passes(
                        "statement builders",
                        at: "Sources/Delivery SQL/Delivery.Message.Record.swift",
                        "extension SQL.Where where From == Delivery.Message.Record {\n  func of(_ id: Delivery.Message.ID) -> Self {\n    "
                            + "self.where { $0.id.eq(id.text) }\n  }\n"
                            + "  func cancel(at moment: Int) -> SQL.UpdateOf<From> {\n    update { $0.cancelled = #bind(moment) }\n  }\n}\n"
                            + "extension Delivery.Message.Record.Definition {\n  var made: SQL.Where<Delivery.Attempt.Record> { "
                            + "Delivery.Attempt.Record.where { $0.message.eq(id) } }\n"
                            + "  var open: some SQL.Query.Expression<Bool> { cancelled.is(nil) }\n}"
                    ),
                    .breach(
                        "real logic beside a statement builder",
                        at: "Sources/Delivery SQL/Delivery.Message.Record.swift",
                        "extension SQL.Where where From == Delivery.Message.Record {\n  func of(_ id: Int) -> Self {\n    self.where { "
                            + "$0.id.eq(id) }\n  }\n}\n"
                            + "extension Delivery.Message {\n  func total() -> Int { count * 2 }\n}"
                    ),
                    .passes(
                        "shells are free",
                        at: "Sources/App Feature/Monitor.State.swift",
                        "extension Monitor.State {\n  mutating func project(now: Date) { projection = .init(self, now: now) ; count += 1 }\n}"
                    ),
                    .passes(
                        "composition is a shell",
                        at: Lint.Place(
                            "Sources/App/Dependency.Values.swift",
                            beside: Lint.Place.Surroundings(files: ["Sources/App Feature/Monitor.swift": "struct Monitor {}"])
                        ),
                        "extension Dependency.Values {\n  mutating func bootstrap() { spindles = .live; sessions = .local }\n}"
                    ),
                    .passes(
                        "tests and hosts are free",
                        at: "Tests/App Tests/Suite.swift",
                        "struct Suite {\n  func store() -> Int { 1 + 1 }\n}"
                    ),
                    .passes(
                        "actor",
                        at: "Sources/Core/Sampler.swift",
                        "actor Sampler {\n  func run() { count += 1 }\n}"
                    ),
                    .passes(
                        "actor extension",
                        at: Lint.Place(
                            "Sources/Core/Sampler+Run.swift",
                            beside: Lint.Place.Surroundings(files: ["Sources/Core/Sampler.swift": "actor Sampler {}"])
                        ),
                        "extension Sampler {\n  func run() { count += 1 }\n}"
                    ),
                    .passes(
                        "protocol requirement and default",
                        at: "Sources/Core/Interface.swift",
                        "protocol Interface {\n  func run()\n}\nextension Interface {\n  func run() { print(1) }\n}"
                    ),
                    .breach(
                        "witness",
                        at: Lint.Place(
                            "Sources/Core/Live.swift",
                            beside: Lint.Place.Surroundings(files: ["Sources/Core/Interface.swift": "protocol Interface { func run() }"])
                        ),
                        "struct Live: Interface {\n  func run() { print(1) }\n  func helper() { print(2) }\n}"
                    ),
                    .breach(
                        "standard witnesses",
                        at: Lint.Place(
                            "Sources/Core/Report.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Core/Report+Type.swift": "struct Report: Hashable, CustomStringConvertible, Identifiable {}"
                            ])
                        ),
                        "extension Report {\n  func hash(into hasher: inout Hasher) { hasher.combine(1) }\n"
                            + "  var description: String { \"\\(1)\" }\n  var id: Int { 1 + 1 }\n  func digest() -> String { \"\" + \"\" }\n}"
                    ),
                    .passes(
                        "framework witness in an extension of the conforming type",
                        at: Lint.Place(
                            "Sources/Core MetricKit/Subscriber.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Core MetricKit/Subscriber+Type.swift": "final class Subscriber: NSObject, MXMetricManagerSubscriber "
                                    + "{}"
                            ])
                        ),
                        "extension Subscriber {\n  func didReceive(_ payloads: [MXDiagnosticPayload]) { print(1) }\n}"
                    ),
                    .passes(
                        "witness through a refining protocol",
                        at: Lint.Place(
                            "Sources/Core Platform/Bridge.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Core Platform/Bridge+Type.swift": "final class Bridge: NSObject, @MainActor Delegate {}",
                                "Sources/Core Platform/Delegate.swift": "@MainActor protocol Delegate: SPUUpdaterDelegate, "
                                    + "SPUStandardUserDriverDelegate {}",
                            ])
                        ),
                        "extension Bridge {\n  func standardUserDriverWillFinishUpdateSession() { print(1) }\n}"
                    ),
                    .breach(
                        "witness through a refinement named like its parent",
                        at: Lint.Place(
                            "Sources/Core/Gallery.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Core/Launch.Film.swift": "extension Launch {\n  protocol Film: Montage.Film { var palette: Int { get "
                                    + "} }\n}",
                                "Sources/Core/Montage.Film.swift": "extension Montage {\n  protocol Film { var body: Int { get } }\n}",
                            ])
                        ),
                        "struct Gallery: Launch.Film {\n  var palette: Int { 1 + 1 }\n  func helper() { print(2) }\n}"
                    ),
                    .passes(
                        "witness through a refinement named like a parent in another package",
                        at: Lint.Place(
                            "Sources/Core/Forest.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Core/Fairytale.Place.swift": "extension Fairytale {\n  protocol Place: Story.Painting.Place {}\n}"
                            ])
                        ),
                        "struct Forest: Fairytale.Place {\n  var body: Int { 1 + 1 }\n}"
                    ),
                    .breach(
                        "nested type named like another",
                        at: Lint.Place(
                            "Sources/Core/Activation.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Core/Activation+Type.swift": "struct Activation { struct State {} }",
                                "Sources/Core/Session.swift": "enum Session { enum State: String, Codable { case on } }",
                            ])
                        ),
                        "extension Activation.State {\n  mutating func refresh() { count += 1 }\n}"
                    ),
                    .breach(
                        "primary target beside its feature",
                        at: Lint.Place(
                            "Sources/Acme Books/Book.swift",
                            beside: Lint.Place.Surroundings(files: ["Sources/Acme Books Feature/Shelf.swift": "import Acme_Books"])
                        ),
                        "struct Book {\n  var title: String { \"\" + \"\" }\n}"
                    ),
                    .passes(
                        "override objc and coordinator",
                        at: "Sources/Core AppKit/Window.swift",
                        "final class Window: NSPanel {\n  override func close() { print(1) }\n  @objc func quit() { print(1) }\n}\n"
                            + "extension Field {\n  final class Coordinator {\n    func changed() { print(1) }\n  }\n}"
                    ),
                    .passes(
                        "local and free",
                        at: "Sources/Core/Sample.swift",
                        "func free() {}\nstruct Sample {\n  static func run() {\n    func local() { print(1) }\n  }\n}"
                    ),
                ]
            )
        }
    }
#endif
