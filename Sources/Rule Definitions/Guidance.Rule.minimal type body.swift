#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `minimal type body`: Self {
            Self(
                "minimal type body",
                statement: "type bodies MUST contain ONLY stored properties, the canonical initializer(s), (for classes / "
                    + "~Copyable types) `deinit`, and the members Swift does not let out of a body: a method, computed property "
                    + "or subscript of a class that is marked `open` or that a subclass in the package overrides, the "
                    + "`static subscript(_enclosingInstance:wrapped:storage:)` of a `@propertyWrapper`, and a typealias named "
                    + "as a generic parameter of a type that encloses its type.",
                reason: "Methods, computed properties, static members, nested types, and protocol conformances belong in "
                    + "extensions. Minimal bodies make storage layout immediately visible and separate stable data from "
                    + "evolving behavior.",
                basis: .judgement("API-IMPL-008"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "the members of a struct, class, actor or enum body outside `Tests/`; local types, macro-attributed types, syntax "
                        + "visitors and tracked members are passed over",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "function-local type",
                        at: "Tests/Structure Tests/Local.swift",
                        "func f() { struct Local { var value: Int; func read() -> Int { value } } }"
                    ),
                    .breach(
                        "method",
                        at: "Sources/Structure Core/Value.swift",
                        "struct Value { func read() -> Int { 0 } }"
                    ),
                    .passes(
                        "method in tests",
                        at: "Tests/Structure Core Tests/Value.swift",
                        "struct Value { func read() -> Int { 0 } }"
                    ),
                    .passes(
                        "storage and initializer",
                        at: "Sources/Structure Core/Value.swift",
                        "struct Value { let raw: Int; init(raw: Int) { self.raw = raw } }"
                    ),
                    .passes(
                        "override",
                        at: "Sources/Structure Core/Walker.swift",
                        "class Walker: Base { override func visit() -> Int { 0 } }"
                    ),
                    .passes(
                        "open member",
                        at: "Sources/Structure Core/Walker.swift",
                        "open class Walker { open func visit() {} }"
                    ),
                    .passes(
                        "overridden member",
                        at: "Sources/Structure Core/Walker.swift",
                        "class Walker { func visit() {} }\nfinal class Leaf: Walker { override func visit() {} }"
                    ),
                    .breach(
                        "member of a class that is only not final",
                        at: "Sources/Structure Core/Walker.swift",
                        "class Walker { func visit() {} }"
                    ),
                    .passes(
                        "enclosing-instance subscript",
                        at: "Sources/Structure Core/Box.swift",
                        "@propertyWrapper struct Box<Value> { var wrappedValue: Value\n"
                            + "    static subscript<Owner>(_enclosingInstance owner: Owner, "
                            + "wrapped wrapped: Int, storage storage: Int) -> Value { fatalError() } }"
                    ),
                    .breach(
                        "other subscript of a property wrapper",
                        at: "Sources/Structure Core/Box.swift",
                        "@propertyWrapper struct Box { var wrappedValue: Int; static subscript(index: Int) -> Int { index } }"
                    ),
                    .passes(
                        "typealias of an outer generic parameter",
                        at: "Sources/Structure Core/Map.swift",
                        "struct Map<Failure> {}\nextension Map { struct Inner<Upstream> { typealias Failure = Upstream } }"
                    ),
                    .breach(
                        "other typealias in a nested type",
                        at: "Sources/Structure Core/Map.swift",
                        "struct Map<Failure> {}\nextension Map { struct Inner<Upstream> { typealias Input = Upstream } }"
                    ),
                    .passes(
                        "extension method",
                        at: "Sources/Structure Core/Value+Read.swift",
                        "extension Value { func read() -> Int { 0 } }"
                    ),
                    .passes(
                        "toolchain tracking",
                        at: "Sources/Structure Core/Value.swift",
                        "struct Value<S> {\n    // WHY: a toolchain bug.\n    // TRACKING: rule-codes/toolchain-issues#9\n"
                            + "    typealias Element = S\n    let raw: Int\n}"
                    ),
                    .passes(
                        "property wrapper",
                        at: "Sources/Structure Core/Box.swift",
                        "@propertyWrapper struct Box { var storage: Int; "
                            + "var wrappedValue: Int { get { storage } set { storage = newValue } }; "
                            + "var projectedValue: Box { self } }"
                    ),
                    .passes(
                        "init accessor",
                        at: "Sources/Structure Core/Value.swift",
                        "struct Value { var raw: Int; var doubled: Int { "
                            + "@storageRestrictions(initializes: raw) init { raw = newValue / 2 } "
                            + "get { raw * 2 } set { raw = newValue / 2 } } }"
                    ),
                    .breach(
                        "property wrapper other member",
                        at: "Sources/Structure Core/Box.swift",
                        "@propertyWrapper struct Box { var wrappedValue: Int; var doubled: Int { wrappedValue * 2 } }"
                    ),
                    .passes(
                        "app scene body",
                        at: "Hosts/Guestbook/App.swift",
                        "import SwiftUI\n@main struct App: SwiftUI.App { let book = 0\n"
                            + "    var body: some Scene { WindowGroup { Text(\"\") } } }"
                    ),
                    .breach(
                        "app other member",
                        at: "Hosts/Guestbook/App.swift",
                        count: 2,
                        "import SwiftUI\n@main struct App: SwiftUI.App { var body: some Scene { WindowGroup { Text(title) } }\n"
                            + "    var title: String { \"\" }\n    func launch() {} }"
                    ),
                    .breach(
                        "scene body outside the entry point",
                        at: "Sources/Guestbook SwiftUI/Window.swift",
                        "import SwiftUI\nstruct Window: Scene { var body: some Scene { WindowGroup { Text(\"\") } } }"
                    ),
                ]
            )
        }
    }
#endif
