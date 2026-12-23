#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_View

    @Suite
    struct `SwiftUI Tests` {
        @Suite struct Unit {}
        @Suite struct Integration {}
    }

    extension `SwiftUI Tests` {
        static let rules: [Lint.Rule] = [
            .`with animation`, .`animation modifier`, .`state identity`, .`view state`, .`view logic`,
            .`unanimated binding`,
        ]

        static func findings(
            _ rule: Lint.Rule,
            _ source: Swift::String,
            file: Swift::String = "Sources/Almanac SwiftUI/Screen.swift"
        ) -> [Diagnostic.Record] {
            rule.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
        }

        static func view(_ body: Swift::String) -> Swift::String {
            """
            struct Screen: View {
              let store: StoreOf<Feature>
              var body: some View {
                \(body)
              }
            }
            """
        }
    }

    extension `SwiftUI Tests`.Unit {
        @Test
        func `non-view type does not fire`() {
            let source = """
                struct Model {
                  func run() { withAnimation { }; _ = items.filter { $0 }; _ = Date() }
                }
                """
            #expect(`SwiftUI Tests`.findings(.`with animation`, source).isEmpty)
            #expect(`SwiftUI Tests`.findings(.`view logic`, source).isEmpty)
        }

        @Test
        func `qualified SwiftUI.View conformer fires`() {
            let source = """
                extension Almanac { struct View: SwiftUI.View { var body: some SwiftUI.View { Text("A").onAppear { } } } }
                """
            #expect(`SwiftUI Tests`.findings(.`view logic`, source).count == 1)
        }

        @Test
        func `a type made a view by a View macro fires, with its extensions`() {
            let source = """
                extension Almanac {
                  @View(Almanac.self)
                  struct View { @State private var sweep = false; let close: () -> Void }
                }
                extension Almanac.View { var body: some SwiftUI.View { Text("A").onAppear { } } }
                """
            #expect(`SwiftUI Tests`.findings(.`view state`, source).count == 2)
            #expect(`SwiftUI Tests`.findings(.`view logic`, source).count == 1)
        }

        @Test
        func `a type under another macro is not a view`() {
            let source = """
                @Feature struct Row { @State var expanded = false; func run() { _ = items.filter { $0 } } }
                """
            #expect(`SwiftUI Tests`.findings(.`view state`, source).isEmpty)
            #expect(`SwiftUI Tests`.findings(.`view logic`, source).isEmpty)
        }

        @Test
        func `extension of a view in the same file fires`() {
            let source = """
                extension Almanac { struct Row: View { var body: some View { header } } }
                extension Almanac.Row { var header: some View { Text(Date().description) } }
                """
            #expect(`SwiftUI Tests`.findings(.`view logic`, source).count == 1)
        }

        @Test
        func `extension adding View conformance fires`() {
            let source = """
                extension Row: View { var body: some View { Text("A").task { } } }
                """
            #expect(`SwiftUI Tests`.findings(.`view logic`, source).count == 1)
        }

        @Test
        func `nested non-view type inside a view does not fire`() {
            let source = """
                struct Screen: View {
                  var body: some View { Text("A") }
                  enum Layout { static func sorted(_ x: [Int]) -> [Int] { x.sorted() } }
                }
                """
            #expect(`SwiftUI Tests`.findings(.`view logic`, source).isEmpty)
        }

        @Test
        func `extension of a view declared in another file fires`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Sources/Almanac SwiftUI/Almanac.Row.swift": "extension Almanac { struct Row: View { var body: some View { header } } }",
                "Sources/Almanac SwiftUI/Almanac.Row+Header.swift": "extension Almanac.Row { var header: some View { Text(\"\").onAppear { } } }",
                "Sources/Almanac SwiftUI/Almanac.Model.swift": "extension Almanac.Model { func f() { _ = xs.map { $0 } } }",
            ])
            let header = Lint.Rule.`view logic`.observe(
                fixture.parsed("Sources/Almanac SwiftUI/Almanac.Row+Header.swift"),
                .warning
            ).findings
            #expect(header.count == 1)
            let model = Lint.Rule.`view logic`.observe(
                fixture.parsed("Sources/Almanac SwiftUI/Almanac.Model.swift"),
                .warning
            ).findings
            #expect(model.isEmpty)
        }

        @Test
        func `bare filename view still fires`() {
            let source = `SwiftUI Tests`.view("Button(\"A\") { withAnimation { } }")
            #expect(`SwiftUI Tests`.findings(.`with animation`, source, file: "Screen.swift").count == 1)
        }
    }

    extension `SwiftUI Tests`.Unit {
        @Test
        func `withAnimation and SwiftUI.withAnimation fire`() {
            let source = `SwiftUI Tests`.view(
                "Button(\"A\") { withAnimation(.default) { flag.toggle() }; SwiftUI.withAnimation { } }"
            )
            #expect(`SwiftUI Tests`.findings(.`with animation`, source).count == 2)
        }

        @Test
        func `withAnimation around store sends is the gesture form and does not fire`() {
            let source = `SwiftUI Tests`.view(
                """
                Button("A") { withAnimation { store.send(.selectAllButtonTapped) } }
                    Button("B") { withAnimation(.snappy) { self.store.send(.a); store.send(.b) } }
                    Button("C") { SwiftUI.withAnimation(.default, { store.send(.c) }) }
                """
            )
            #expect(`SwiftUI Tests`.findings(.`with animation`, source).isEmpty)
        }

        @Test
        func `near miss: withAnimation around anything besides store sends fires`() {
            let source = `SwiftUI Tests`.view(
                """
                Button("A") { withAnimation { store.send(.a); flag.toggle() } }
                    Button("B") { withAnimation { model.send(.b) } }
                    Button("C") { withAnimation { _ = store.send(.c) } }
                    Button("D") { withAnimation { store.state.value = 1 } }
                """
            )
            #expect(`SwiftUI Tests`.findings(.`with animation`, source).count == 4)
        }

        @Test
        func `withTransaction does not fire`() {
            let source = `SwiftUI Tests`.view("Button(\"A\") { withTransaction(t) { } }")
            #expect(`SwiftUI Tests`.findings(.`with animation`, source).isEmpty)
        }
    }

    extension `SwiftUI Tests`.Unit {
        @Test
        func `unscoped and value-scoped animation and animated non-store bindings fire`() {
            let source = `SwiftUI Tests`.view(
                """
                Text("A")
                      .animation(.default, value: store.count)
                      .animation(.spring)
                    Toggle("B", isOn: $store.flag.animation())
                    Toggle("C", isOn: $flag.animation(.easeIn))
                """
            )
            #expect(`SwiftUI Tests`.findings(.`animation modifier`, source).count == 3)
        }

        @Test
        func `the binding form does not fire`() {
            let source = `SwiftUI Tests`.view(
                """
                Toggle("B", isOn: $store.flag.animation())
                    Toggle("C", isOn: $store.filter.isActive.animation(.snappy))
                    TextField("D", text: self.$store.query.animation())
                """
            )
            #expect(`SwiftUI Tests`.findings(.`animation modifier`, source).isEmpty)
        }

        @Test
        func `near miss: a binding not rooted at the store still fires`() {
            let source = `SwiftUI Tests`.view(
                """
                Toggle("A", isOn: $model.flag.animation())
                    Toggle("B", isOn: $storeCopy.flag.animation())
                    Toggle("C", isOn: other.$store.flag.animation())
                """
            )
            #expect(`SwiftUI Tests`.findings(.`animation modifier`, source).count == 3)
        }

        @Test
        func `transitions do not fire, a body-scoped animation does`() {
            let source = `SwiftUI Tests`.view(
                """
                Text("A")
                      .transition(.opacity)
                      .contentTransition(.numericText())
                      .symbolEffect(.bounce, value: store.count)
                      .animation(.default) { $0.opacity(1) }
                    Text(store.title.animation)
                """
            )
            #expect(`SwiftUI Tests`.findings(.`animation modifier`, source).count == 1)
        }
    }

    extension `SwiftUI Tests`.Unit {
        @Test
        func `state-driven identity fires`() {
            let source = `SwiftUI Tests`.view(
                "Text(\"A\").id(store.document).id(selection).id(\"row-\\(store.id)\")"
            )
            #expect(`SwiftUI Tests`.findings(.`state identity`, source).count == 3)
        }

        @Test
        func `literal and static identity does not fire`() {
            let source = `SwiftUI Tests`.view(
                "Text(\"A\").id(\"header\").id(1).id(-1).id(true).id(Anchor.top).id(Self.anchor).id(.bottom).id(Almanac.Anchor.top)"
            )
            #expect(`SwiftUI Tests`.findings(.`state identity`, source).isEmpty)
        }

        @Test
        func `ForEach id label does not fire`() {
            let source = `SwiftUI Tests`.view("ForEach(store.rows, id: \\.id) { Text($0.title) }")
            #expect(`SwiftUI Tests`.findings(.`state identity`, source).isEmpty)
        }
    }

    extension `SwiftUI Tests`.Unit {
        @Test
        func `state wrappers fire`() {
            let source = """
                struct Screen: View {
                  @State private var expanded = false
                  @StateObject var model = Model()
                  @ObservedObject var other: Other
                  @AppStorage("k") var stored = 0
                  @SceneStorage("s") var scene = ""
                  @SwiftUI.State var qualified = 1
                  var body: some View { Text("A") }
                }
                """
            #expect(`SwiftUI Tests`.findings(.`view state`, source).count == 6)
        }

        @Test
        func `stored closures fire and computed ones do not`() {
            let source = """
                struct Screen: View {
                  let onTap: () -> Void
                  var onClose: (@MainActor @Sendable (Int) -> Void)?
                  var action: (() -> Void)! { didSet { } }
                  var computed: () -> Void { { } }
                  static let shared: () -> Void = { }
                  var body: some View { Text("A") }
                }
                """
            #expect(`SwiftUI Tests`.findings(.`view state`, source).count == 3)
        }

        @Test
        func `observable class properties fire`() {
            let source = """
                @Observable final class Model {}
                struct Screen: View {
                  let model: Model
                  var optional: Model?
                  let made = Model()
                  var body: some View { Text("A") }
                }
                """
            #expect(`SwiftUI Tests`.findings(.`view state`, source).count == 3)
        }

        @Test
        func `a hover flag passes only as the single private Bool in the Hover modifier`() {
            func hover(_ properties: Swift::String, named name: Swift::String = "Hover", conforming: Swift::String = "ViewModifier") -> Swift::String {
                """
                struct \(name): \(conforming) {
                  \(properties)
                  func body(content: Content) -> some View { content.onHover { hovering = $0 } }
                }
                """
            }
            let findings = { (source: Swift::String) in `SwiftUI Tests`.findings(.`view state`, source).count }
            #expect(findings(hover("@State private var hovering = false")) == 0)
            #expect(findings(hover("@State private var hovering: Bool = false")) == 0)
            #expect(findings(hover("@State private var hovering = false", named: "Highlight")) == 1)
            #expect(findings(hover("@State var hovering = false")) == 1)
            #expect(findings(hover("@State private var hovering = 0")) == 1)
            #expect(findings(hover("@State private var hovering = false\n  @State private var pressed = false")) == 2)
            let row = """
                struct Row: View {
                  @State private var hovering = false
                  var body: some View { Text("A").onHover { hovering = $0 } }
                }
                """
            #expect(findings(row) == 1)
        }

        @Test
        func `allowed properties do not fire`() {
            let source = """
                struct Screen: View {
                  let store: StoreOf<Feature>
                  @Bindable var bound: StoreOf<Feature>
                  @Namespace var namespace
                  @FocusState var focused: Bool
                  @ScaledMetric var size = 12.0
                  @GestureState var drag = CGSize.zero
                  @Environment(\\.dismiss) var dismiss
                  let title: String
                  var body: some View { Text("A") }
                }
                """
            #expect(`SwiftUI Tests`.findings(.`view state`, source).isEmpty)
        }
    }

    extension `SwiftUI Tests`.Unit {
        @Test(arguments: [
            "xs.filter { $0 }", "xs.sorted()", "xs.sort()", "xs.reduce(0, +)", "xs.map(\\.id)",
            "xs.compactMap { $0 }", "xs.flatMap { $0 }", "xs.first(where: { $0 })", "xs.first { $0 }",
            "xs.last(where: { $0 })", "xs.contains(where: { $0 })", "xs.min()", "xs.max(by: <)",
            "xs.allSatisfy { $0 }", "Set(xs)", "Set<Int>()", "Dictionary(grouping: xs) { $0 }",
            "[Int: Int]()", "Task { }", "Task.detached { }", "Date()", "Date.now", "UUID()",
            "UserDefaults.standard", "FileManager.default", "Store(initialState: .init()) { Feature() }",
            "store.modify { _ in }",
        ])
        func `each logic form fires once`(expression: Swift::String) {
            let source = `SwiftUI Tests`.view("let _ = \(expression)")
            #expect(`SwiftUI Tests`.findings(.`view logic`, source).count == 1, "\(expression)")
        }

        @Test(arguments: [
            ".task { }", ".task(id: store.id) { }", ".onAppear { }", ".onDisappear { }",
            ".onChange(of: store.x) { }", ".onReceive(publisher) { _ in }",
        ])
        func `each lifecycle modifier fires once`(modifier: Swift::String) {
            let source = `SwiftUI Tests`.view("Text(\"A\")\(modifier)")
            #expect(`SwiftUI Tests`.findings(.`view logic`, source).count == 1, "\(modifier)")
        }

        @Test
        func `map passed to ForEach is not exempt`() {
            let source = `SwiftUI Tests`.view("ForEach(store.rows.map(\\.title), id: \\.self) { Text($0) }")
            #expect(`SwiftUI Tests`.findings(.`view logic`, source).count == 1)
        }

        @Test
        func `store reads, sends and formatting do not fire`() {
            let source = `SwiftUI Tests`.view(
                """
                ForEach(store.rows) { row in Text(row.date, format: .dateTime) }
                    Button("Done") { store.send(.doneTapped) }
                    Text(store.first)
                    Text(store.items.contains(store.item) ? "Y" : "N")
                    Text(Date(timeIntervalSince1970: 0), style: .date)
                """
            )
            #expect(`SwiftUI Tests`.findings(.`view logic`, source).isEmpty)
        }
    }

    extension `SwiftUI Tests`.Unit {
        @Test
        func `representables and their coordinator are exempt`() {
            let source = """
                struct Web: UIViewRepresentable {
                  @State var loaded = false
                  func makeUIView(context: Context) -> WKWebView { withAnimation { }; return WKWebView() }
                  final class Coordinator { func f() { _ = xs.map { $0 }; _ = Date() } }
                }
                struct Mac: SwiftUI.NSViewRepresentable, View {
                  func makeNSView(context: Context) -> NSView { _ = xs.filter { $0 }; return NSView() }
                }
                extension Web { final class Delegate { func f() { _ = xs.sorted() } } }
                """
            for rule in `SwiftUI Tests`.rules {
                #expect(`SwiftUI Tests`.findings(rule, source).isEmpty, "\(rule.id)")
            }
        }

        @Test
        func `near miss: view controller representable is not exempt`() {
            let source = """
                struct Picker: UIViewControllerRepresentable, View {
                  func make() { _ = xs.map { $0 } }
                }
                """
            #expect(`SwiftUI Tests`.findings(.`view logic`, source).count == 1)
        }

        @Test
        func `near miss: a view nested beside a representable still fires`() {
            let source = """
                struct Web: UIViewRepresentable { }
                struct Screen: View { var body: some View { Text("A").onAppear { } } }
                """
            #expect(`SwiftUI Tests`.findings(.`view logic`, source).count == 1)
        }
    }

    extension `SwiftUI Tests`.Unit {
        @Test
        func `an extension of a type that shares its last name with a nested view is not the view`() {
            let source = """
                struct Reading {}
                extension Reading { static var live: [Int] { [1].map { $0 } } }
                enum Organizer { enum View { struct Reading: SwiftUI.View { var body: some SwiftUI.View { Text("A") } } } }
                """
            #expect(`SwiftUI Tests`.findings(.`view logic`, source).isEmpty)
        }

        @Test
        func `an extension of a nested view by its full path is the view`() {
            let source = """
                enum Organizer { struct Reading: View { var body: some View { Text("A") } } }
                extension Organizer.Reading { var rows: [Int] { [1].map { $0 } } }
                """
            #expect(`SwiftUI Tests`.findings(.`view logic`, source).count == 1)
        }

        static func browser(_ body: Swift::String, declaration: Swift::String = "@Bindable var browser: StoreOf<Browser>") -> Swift::String {
            """
            struct Screen: View {
              \(declaration)
              var body: some View {
                \(body)
              }
            }
            """
        }

        @Test(arguments: [
            "@Bindable var browser: StoreOf<Browser>",
            "@Bindable var browser: Model",
            "let browser: Store<Browser.State, Browser.Action>",
        ])
        func `a binding of another feature store is a store binding`(declaration: Swift::String) {
            let animated = Self.browser(
                """
                Toggle("A", isOn: $browser.navigation.open.animation())
                    Toggle("B", isOn: $browser[id: 1].animation(.snappy))
                    Toggle("C", isOn: self.$browser.flag.animation())
                """,
                declaration: declaration
            )
            #expect(`SwiftUI Tests`.findings(.`animation modifier`, animated).isEmpty)
            #expect(`SwiftUI Tests`.findings(.`unanimated binding`, animated).isEmpty)
            let bare = Self.browser("TextField(\"A\", text: $browser.query)", declaration: declaration)
            #expect(`SwiftUI Tests`.findings(.`unanimated binding`, bare).count == 1)
        }

        @Test
        func `a local bindable store and a store declared beside an extension are store bindings`() {
            let local = `SwiftUI Tests`.view("@Bindable var browser = browser\n    Toggle(\"A\", isOn: $browser.flag.animation())")
            #expect(`SwiftUI Tests`.findings(.`animation modifier`, local).isEmpty)
            let split = """
                struct Screen: View { let browser: StoreOf<Browser> }
                extension Screen { var body: some View { Toggle("A", isOn: $browser.flag.animation()) } }
                """
            #expect(`SwiftUI Tests`.findings(.`animation modifier`, split).isEmpty)
        }

        @Test
        func `near miss: a property that is neither a store nor bindable`() {
            let source = Self.browser("Toggle(\"A\", isOn: $browser.flag.animation())", declaration: "@State var browser: Bool")
            #expect(`SwiftUI Tests`.findings(.`animation modifier`, source).count == 1)
        }

        @Test(arguments: ["$store.x.animation()[id]", "$store.x[id].animation()", "$store.x.animation()[id].y"])
        func `animation before or after a subscript counts the same`(binding: Swift::String) {
            let source = `SwiftUI Tests`.view("Toggle(\"A\", isOn: \(binding))")
            #expect(`SwiftUI Tests`.findings(.`unanimated binding`, source).isEmpty)
            #expect(`SwiftUI Tests`.findings(.`animation modifier`, source).isEmpty)
        }

        @Test(arguments: ["$store.x[id]", "$store.x[id].y"])
        func `a subscripted store binding without animation is found once`(binding: Swift::String) {
            let source = `SwiftUI Tests`.view("Toggle(\"A\", isOn: \(binding))")
            #expect(`SwiftUI Tests`.findings(.`unanimated binding`, source).count == 1)
        }
    }

    extension `SwiftUI Tests`.Integration {
        @Test
        func `controls hold for every rule`() {
            for rule in `SwiftUI Tests`.rules {
                let outcomes = rule.outcomes()
                #expect(outcomes.contains { $0.expected.count > 0 }, "\(rule.id)")
                for outcome in outcomes { #expect(outcome.holds, "\(outcome)") }
            }
        }

        @Test
        func `messages state what they check and the fix`() {
            let source = `SwiftUI Tests`.view("Button(\"A\") { withAnimation { } }")
            let message = `SwiftUI Tests`.findings(.`with animation`, source).first?.message ?? ""
            #expect(message.contains("This rule checks for `withAnimation` calls"))
            #expect(message.contains("Fix:"))
        }
    }
#endif
