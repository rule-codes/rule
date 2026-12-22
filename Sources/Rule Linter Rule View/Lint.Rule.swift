public import Lint
internal import Lint_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {

    public static let `with animation` = Lint.Rule(
        id: "with animation",
        default: .warning,
        controls: [
            .init(
                id: "with animation in view",
                source: """
                    struct Row: View {
                      let store: StoreOf<Feature>
                      var body: some View {
                        Button("Flag") { withAnimation { flagged.toggle() } }
                      }
                    }
                    """,
                path: "Controls/WithAnimation.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "with animation around a store send",
                source: """
                    struct Row: View {
                      let store: StoreOf<Feature>
                      var body: some View {
                        Button("Select All") { withAnimation { store.send(.selectAllButtonTapped) } }
                      }
                    }
                    """,
                path: "Controls/WithAnimationSend.swift",
                expectation: .clean
            ),
            .init(
                id: "with animation outside view",
                source: """
                    struct Model {
                      func run() { withAnimation { } }
                    }
                    """,
                path: "Controls/WithAnimationModel.swift",
                expectation: .clean
            ),
            .init(
                id: "with animation around a store send in a swift-feature view",
                source: """
                    @View(Retrievals.self) struct View {
                      var body: some View {
                        Button("Select All") { withAnimation { store.send(.selectAllButtonTapped) } }
                      }
                    }
                    """,
                path: "Controls/WithAnimationFeatureSend.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.SwiftUI.observe(
            .withAnimation,
            identifier: "with animation",
            statement: "A view animates only store sends: `withAnimation` wraps `store.send(…)` and nothing else.",
            message: "This rule checks for `withAnimation` calls \(Lint.SwiftUI.scope) whose body is "
                + "anything other than `store.send(...)` calls. `withAnimation { store.send(.case) }` is how "
                + "every gesture animates, whether or not the action writes the database. Fix: "
                + "animate only store sends; state lives in the store, and a change from the database animates "
                + "through the feature's `Observing(...).animation()`."
        )
    )

    public static let `animation modifier` = Lint.Rule(
        id: "animation modifier",
        default: .warning,
        controls: [
            .init(
                id: "animation modifier unscoped and non-store binding",
                source: """
                    struct Row: View {
                      @Bindable var store: StoreOf<Feature>
                      var body: some View {
                        Toggle("Flag", isOn: $model.flagged.animation())
                          .animation(.default)
                      }
                    }
                    """,
                path: "Controls/AnimationModifier.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "animation modifier value and store binding",
                source: """
                    struct Row: View {
                      @Bindable var store: StoreOf<Feature>
                      var body: some View {
                        Toggle("Flag", isOn: $store.flagged.animation())
                      }
                    }
                    """,
                path: "Controls/AnimationModifierStoreBinding.swift",
                expectation: .clean
            ),
            .init(
                id: "animation modifier scoped to a value or a body",
                source: """
                    struct Row: View {
                      let store: StoreOf<Feature>
                      var body: some View {
                        Text("A")
                          .animation(.default, value: store.flagged)
                          .animation(.default) { $0.opacity(1) }
                      }
                    }
                    """,
                path: "Controls/AnimationModifierScoped.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "animation modifier transition",
                source: """
                    struct Row: View {
                      var body: some View { Text("A").transition(.opacity) }
                    }
                    """,
                path: "Controls/AnimationModifierTransition.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.SwiftUI.observe(
            .animationModifier,
            identifier: "animation modifier",
            citation: "A4",
            statement:
                "A view animates where a change happens: no `.animation(_:)`, `.animation(_:value:)` or `.animation(_:body:)`, and no `Binding.animation(_:)` on a binding that is no store binding.",
            message: "This rule checks for `.animation(_:)`, `.animation(_:value:)`, `.animation(_:body:)` and "
                + "`Binding.animation(_:)` on a binding that is no store binding (one rooted at `$store`, or at the projected "
                + "value of a `Store` or a `@Bindable` property) \(Lint.SwiftUI.scope). An animation "
                + "scoped to a subtree cannot animate a change outside it, such as a panel's size, and animates "
                + "its value whichever path changed it. Fix: animate where the "
                + "change happens: `withAnimation { store.send(...) }` for a gesture, `$store.x.animation()` for "
                + "a binding; declare how views come and go with `.transition`, `.contentTransition` and "
                + "`.symbolEffect`."
        )
    )

    public static let `state identity` = Lint.Rule(
        id: "state identity",
        default: .warning,
        controls: [
            .init(
                id: "state identity driven by state",
                source: """
                    struct Detail: View {
                      let store: StoreOf<Feature>
                      var body: some View { Text(store.title).id(store.document) }
                    }
                    """,
                path: "Controls/StateIdentity.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "state identity static member",
                source: """
                    struct Detail: View {
                      var body: some View { Text("A").id(Anchor.top).id("header").id(.bottom) }
                    }
                    """,
                path: "Controls/StateIdentityStatic.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.SwiftUI.observe(
            .stateIdentity,
            identifier: "state identity",
            citation: "S5",
            statement: "A view's `.id(_:)` takes a literal or a static member, never state.",
            message: "This rule checks `.id(_:)` whose argument is neither a literal nor a static "
                + "member, \(Lint.SwiftUI.scope). Identity driven by state discards the view's identity on "
                + "every change, so rows cannot move and transitions replay. Fix: drop the `.id`, or use a "
                + "literal or static member; let `ForEach` identity follow each row's own `id`."
        )
    )

    public static let `view state` = Lint.Rule(
        id: "view state",
        default: .warning,
        controls: [
            .init(
                id: "view state wrapper and closure",
                source: """
                    struct Row: View {
                      @State var expanded = false
                      let onTap: () -> Void
                      var body: some View { Text("A") }
                    }
                    """,
                path: "Controls/ViewState.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "view state reads the database",
                source: """
                    struct Inbox: View {
                      @FetchAll var letters: [Letter]
                      @Dependency(\\.defaultDatabase) var database
                      var body: some View { List(letters) { Text($0.title) } }
                    }
                    """,
                path: "Controls/ViewStateDatabase.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "view state allowed properties",
                source: """
                    struct Row: View {
                      @Bindable var store: StoreOf<Feature>
                      @Namespace var namespace
                      @FocusState var focused: Bool
                      var body: some View { Text("A") }
                    }
                    """,
                path: "Controls/ViewStateAllowed.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let message =
                "This rule checks view properties declared with `@State`, `@StateObject`, "
                + "`@ObservedObject`, `@AppStorage` or `@SceneStorage`, properties whose type is an "
                + "`@Observable` class declared in this package, and stored properties of function type, "
                + "\(Lint.SwiftUI.scope). A view holds no state; the one exception is the hover flag of "
                + "`\(Lint.SwiftUI.Hover.modifiers.sorted().joined(separator: "`, `"))`. Fix: move "
                + "the state into the feature's `State` and read it through `store`; replace a stored closure with "
                + "`store.send(.case)`; anything persisted lives in SQLite."
            return Lint.SwiftUI.Visitor.hits(in: source.tree, index: Lint.Rule.Scope.Index.of(source))
                .filter { $0.kind == .viewState && !Lint.SwiftUI.Hover.allows($0.node) }
                .map { hit in
                    Lint.Scope.record(
                        at: hit.node,
                        in: source,
                        severity: severity,
                        identifier: "view state",
                        message: "[view state] [S2] [S3]: A view holds no state: no `@State` or other stored wrapper, "
                            + "no `@Observable` class and no stored closure. Here: \(hit.detail). \(message)"
                    )
                }
        }
    )

    public static let `view logic` = Lint.Rule(
        id: "view logic",
        default: .warning,
        controls: [
            .init(
                id: "view logic algorithm and lifecycle",
                source: """
                    struct List: View {
                      let store: StoreOf<Feature>
                      var body: some View {
                        ForEach(store.rows.filter(\\.visible)) { Text($0.title) }
                          .onAppear { store.send(.appeared) }
                      }
                    }
                    """,
                path: "Controls/ViewLogic.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "view logic opens and places search",
                source: """
                    struct Inbox: View {
                      var body: some View {
                        Button("Open") { UIApplication.shared.open(url); NSWorkspace.shared.open(url) }
                          .searchable(text: $query, placement: .navigationBarDrawer)
                      }
                    }
                    """,
                path: "Controls/ViewLogicOpen.swift",
                expectation: .findings(3)
            ),
            .init(
                id: "view logic store reads",
                source: """
                    struct List: View {
                      let store: StoreOf<Feature>
                      var body: some View {
                        ForEach(store.rows) { row in Text(row.title) }
                        Button("Done") { store.send(.doneTapped) }
                      }
                    }
                    """,
                path: "Controls/ViewLogicStore.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.SwiftUI.observe(
            .viewLogic,
            identifier: "view logic",
            citation: "S3 T7 D3",
            statement: "A view computes nothing: no collection work, no task, no lifecycle modifier, no clock, no identifier and no service.",
            message: "This rule checks calls to filter, sorted, sort, reduce, map, compactMap, flatMap, "
                + "first(where:), last(where:), contains(where:), min, max and allSatisfy (including "
                + "`.map` passed to `ForEach`); Set and Dictionary construction; `Task`; the `.task`, "
                + "`.onAppear`, `.onDisappear`, `.onChange` and `.onReceive` modifiers; `Date()`, "
                + "`Date.now`, `UUID()`, `UserDefaults` and `FileManager`; `Store(` initialisation; and "
                + "`store.modify` — \(Lint.SwiftUI.scope). Fix: compute it in SQL (a `@Selection` with "
                + "exactly the columns the row shows) or in the feature, and have the view read `store` "
                + "members and send actions."
        )
    )

    public static let `unanimated send` = Lint.Rule(
        id: "unanimated send",
        default: .warning,
        controls: [
            .init(
                id: "unanimated send in a button and a binding",
                source: """
                    struct Row: View {
                      let store: StoreOf<Feature>
                      var body: some View {
                        Button("Pause") { store.send(.pauseButtonTapped) }
                        Toggle("On", isOn: Binding(get: { store.on }, set: { store.send(.toggled($0)) }))
                      }
                    }
                    """,
                path: "Controls/UnanimatedSend.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "animated send",
                source: """
                    struct Row: View {
                      let store: StoreOf<Feature>
                      var body: some View {
                        Button("Pause") { _ = withAnimation { store.send(.pauseButtonTapped) } }
                        Toggle("On", isOn: Binding(get: { store.on }, set: { on in _ = withAnimation { store.send(.toggled(on)) } }))
                      }
                    }
                    """,
                path: "Controls/AnimatedSend.swift",
                expectation: .clean
            ),
            .init(
                id: "send outside a view",
                source: """
                    final class Delegate {
                      func launched() { store.send(.started) }
                    }
                    """,
                path: "Controls/SendOutsideView.swift",
                expectation: .clean
            ),
            .init(
                id: "unanimated send in a swift-feature view",
                source: """
                    @View(Retrievals.self) struct View {
                      var body: some View {
                        Button("Pause") { store.send(.pauseButtonTapped) }
                        Tasks.Failure(store.writes)
                      }
                    }
                    """,
                path: "Controls/UnanimatedSendFeature.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "animated send in a swift-feature view",
                source: """
                    @View(Retrievals.self) struct View {
                      var body: some View {
                        Button("Pause") { _ = withAnimation { store.send(.pauseButtonTapped) } }
                        Tasks.Failure(store.writes)
                      }
                    }
                    """,
                path: "Controls/AnimatedSendFeature.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.SwiftUI.observe(
            .unanimatedSend,
            identifier: "unanimated send",
            statement: "A view sends to the store inside `withAnimation`.",
            message: "This rule checks for `store.send(...)` outside `withAnimation` \(Lint.SwiftUI.scope). Every "
                + "gesture animates where it happens, in one form, whether or not the action writes the database; "
                + "the store runs a send's synchronous work inside the caller's transaction. Fix: "
                + "`_ = withAnimation { store.send(...) }`."
        )
    )

    public static let `unanimated binding` = Lint.Rule(
        id: "unanimated binding",
        default: .warning,
        controls: [
            .init(
                id: "store binding without animation",
                source: """
                    struct Row: View {
                      @Bindable var store: StoreOf<Feature>
                      var body: some View { TextField("Key", text: $store.activation.entry) }
                    }
                    """,
                path: "Controls/UnanimatedBinding.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "store binding with animation",
                source: """
                    struct Row: View {
                      @Bindable var store: StoreOf<Feature>
                      var body: some View { TextField("Key", text: $store.activation.entry.animation()) }
                    }
                    """,
                path: "Controls/AnimatedBinding.swift",
                expectation: .clean
            ),
            .init(
                id: "store binding in a swift-feature view",
                source: """
                    @View(Retrievals.self) struct View {
                      @Bindable var store: Store<Retrievals>
                      var body: some View { TextField("Key", text: $store.entry.animation()) }
                    }
                    """,
                path: "Controls/AnimatedBindingFeature.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.SwiftUI.observe(
            .unanimatedBinding,
            identifier: "unanimated binding",
            statement: "A store binding is handed on with `.animation()`.",
            message: "This rule checks for a store binding (one rooted at `$store`, or at the projected value of a `Store` "
                + "or a `@Bindable` property) handed on without `.animation()` \(Lint.SwiftUI.scope). Fix: "
                + "`$store.x.animation()`."
        )
    )

    public static let `collection reread` = Lint.Rule(
        id: "collection reread",
        default: .warning,
        controls: [
            .init(
                id: "the collection read again inside its ForEach",
                source: """
                    struct Panel: View {
                      let store: StoreOf<Monitor>
                      var body: some View {
                        ForEach(store.works) { work in
                          Text(work.title).opacity(store.works.count > 1 ? 1 : 0.5)
                        }
                      }
                    }
                    """,
                path: "Controls/CollectionReread.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "the element, and another collection",
                source: """
                    struct Panel: View {
                      let store: StoreOf<Monitor>
                      var body: some View {
                        ForEach(store.works) { work in
                          Text(work.title).badge(store.stuck.count)
                        }
                      }
                    }
                    """,
                path: "Controls/CollectionElement.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.SwiftUI.observe(
            .collectionReread,
            identifier: "collection reread",
            statement: "A `ForEach` row reads its element, never the collection it iterates.",
            message: "This rule checks for the collection a `ForEach(store.xs)` iterates, read again inside its "
                + "content \(Lint.SwiftUI.scope). Each row then reads the whole collection on every "
                + "body evaluation. Fix: read what the row needs from its element, or store "
                + "what the rows share in the feature's state."
        )
    )

    public static let `toolbar identity` = Lint.Rule(
        id: "toolbar identity",
        default: .warning,
        controls: [
            .init(
                id: "toolbar id and an id beside a toolbar",
                source: """
                    struct Detail: View {
                      var body: some View {
                        Text("A").toolbar(id: "main") { }
                        Text("B").toolbar { }.id(document)
                      }
                    }
                    """,
                path: "Controls/ToolbarIdentity.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "a toolbar, and an id elsewhere",
                source: """
                    struct Detail: View {
                      var body: some View {
                        Text("A").toolbar { }
                        ScrollView { Text("B").id(Anchor.top) }
                      }
                    }
                    """,
                path: "Controls/ToolbarPlain.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.SwiftUI.observe(
            .toolbarIdentity,
            identifier: "toolbar identity",
            citation: "T3",
            statement: "A toolbar has no identity of its own: no `.toolbar(id:)`, and no `.id` on a view that declares `.toolbar`.",
            message: "This rule checks for `.toolbar(id:)` and for `.id` on a view that declares `.toolbar` "
                + "\(Lint.SwiftUI.scope). A customizable toolbar or a toolbar owner whose identity "
                + "changes makes items move and reappear. Fix: one `.toolbar { }` per column root, with no `.id`."
        )
    )
}

extension Lint.Rule {

    public static let `toolbar hidden` = Lint.Rule(
        id: "toolbar hidden",
        default: .warning,
        controls: [
            .init(
                id: "toolbar hidden item",
                source: """
                    struct Screen: View {
                      var body: some View {
                        List { }.toolbar { ToolbarItem { Button("Edit") { }.hidden() } }
                      }
                    }
                    """,
                path: "Controls/ToolbarHidden.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "toolbar hidden visibility argument",
                source: """
                    struct Screen: View {
                      var body: some View { List { }.toolbar(.hidden, for: .navigationBar) }
                    }
                    """,
                path: "Controls/ToolbarHiddenVisibility.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.SwiftUI.observe(
            .toolbarHidden,
            identifier: "toolbar hidden",
            citation: "T3",
            statement: "A toolbar item is included or omitted, never hidden with `.hidden()`.",
            message: "This rule checks for `.hidden()` inside a `toolbar { }`, `ToolbarItem` or "
                + "`ToolbarItemGroup` builder, \(Lint.SwiftUI.scope). A hidden "
                + "toolbar item still takes its slot. Fix: include or omit the item with `if` over `store` "
                + "state inside the builder."
        )
    )
}

extension Lint.Rule {
    public static let `toolbar condition` = Lint.Rule(
        id: "toolbar condition",
        default: .warning,
        controls: [
            .init(
                id: "toolbar condition optional and nil",
                source: """
                    struct Detail: View {
                      var body: some View {
                        List { }.toolbar {
                          if let note = store.note { ToolbarItem { Button("Share") { } } }
                          if store.draft != nil { ToolbarItem { Button("Send") { } } }
                        }
                      }
                    }
                    """,
                path: "Controls/ToolbarCondition.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "toolbar condition a state flag",
                source: """
                    struct Detail: View {
                      var body: some View {
                        List { }.toolbar { if store.canShare { ToolbarItem { Button("Share") { } } } }
                      }
                    }
                    """,
                path: "Controls/ToolbarConditionFlag.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.SwiftUI.observe(
            .toolbarCondition,
            identifier: "toolbar condition",
            citation: "T2",
            statement: "A toolbar builder includes or omits an item on a flag of the feature's state, never on an "
                + "optional it unwraps or compares with `nil`.",
            message: "Fix: give the state a flag, `canShare`, and test it."
        )
    )

    public static let `toolbar item style` = Lint.Rule(
        id: "toolbar item style",
        default: .warning,
        controls: [
            .init(
                id: "toolbar item style styled and empty items",
                source: """
                    struct Detail: View {
                      var body: some View {
                        List { }.toolbar {
                          ToolbarItem { Button("Share") { }.tint(.blue).frame(width: 44) }
                          ToolbarItem { EmptyView() }
                          ToolbarItem { Label("", systemImage: "square.and.arrow.up") }
                        }
                      }
                    }
                    """,
                path: "Controls/ToolbarItemStyle.swift",
                expectation: .findings(4)
            ),
            .init(
                id: "toolbar item style plain items",
                source: """
                    struct Detail: View {
                      var body: some View {
                        List { }.toolbar { ToolbarItem { Button("Share", systemImage: "square.and.arrow.up") { } } }
                          .background(.thinMaterial)
                      }
                    }
                    """,
                path: "Controls/ToolbarItemPlain.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.SwiftUI.observe(
            .toolbarItemStyle,
            identifier: "toolbar item style",
            citation: "T3",
            statement: "A toolbar item is a plain control with a title: the system draws its glass, background, tint, "
                + "size, place and opacity, and an empty label or `EmptyView` is no item.",
            message: "Fix: take the modifier off, and leave an item out with `if` over the feature's state."
        )
    )

    public static let `toolbar symbol` = Lint.Rule(
        id: "toolbar symbol",
        default: .warning,
        controls: [
            .init(
                id: "toolbar symbol circle, ellipsis, twice and untitled",
                source: """
                    struct Detail: View {
                      var body: some View {
                        List { }.toolbar {
                          ToolbarItem { Button("Add", systemImage: "plus.circle") { } }
                          ToolbarItem { Button("More", systemImage: "ellipsis") { } }
                          ToolbarItem { Button("Share", systemImage: "square.and.arrow.up") { } }
                          ToolbarItem { Button { } label: { Image(systemName: "square.and.arrow.up") } }
                        }
                      }
                    }
                    """,
                path: "Controls/ToolbarSymbol.swift",
                expectation: .findings(4)
            ),
            .init(
                id: "toolbar symbol plain symbols and an overflow menu",
                source: """
                    struct Detail: View {
                      var body: some View {
                        List { }.toolbar {
                          ToolbarItem { Button("Add", systemImage: "plus") { } }
                          ToolbarItem { Menu("More", systemImage: "ellipsis") { Button("Rename") { } } }
                        }
                      }
                    }
                    """,
                path: "Controls/ToolbarSymbolPlain.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.SwiftUI.observe(
            .toolbarSymbol,
            identifier: "toolbar symbol",
            citation: "T4",
            statement: "A toolbar names each symbol once, plain and with a title: no `.circle` symbol, `ellipsis` only "
                + "for an overflow menu, and no image without a title.",
            message: "Fix: `Button(\"Share\", systemImage: \"square.and.arrow.up\")`."
        )
    )

    public static let `animation curve` = Lint.Rule(
        id: "animation curve",
        default: .warning,
        controls: [
            .init(
                id: "animation curve chosen curves",
                source: """
                    struct Detail: View {
                      var body: some View {
                        Toggle("On", isOn: $store.isOn.animation(.spring))
                          .onTapGesture { withAnimation(.easeInOut) { store.send(.tapped) } }
                      }
                    }
                    """,
                path: "Controls/AnimationCurve.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "animation curve the default",
                source: """
                    struct Detail: View {
                      var body: some View {
                        Toggle("On", isOn: $store.isOn.animation())
                          .onTapGesture { withAnimation { store.send(.tapped) } }
                      }
                    }
                    """,
                path: "Controls/AnimationCurveDefault.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.SwiftUI.observe(
            .animationCurve,
            identifier: "animation curve",
            citation: "A4",
            statement: "An app animates with the system's default animation: `withAnimation`, `Binding.animation` and "
                + "`Observing(…).animation` take no curve.",
            message: "Fix: drop the argument."
        )
    )

    public static let `view border` = Lint.Rule(
        id: "view border",
        default: .warning,
        controls: [
            .init(
                id: "view border border and stroke",
                source: """
                    struct Card: View {
                      var body: some View {
                        Text("A").border(.gray)
                        RoundedRectangle(cornerRadius: 8).stroke(.gray)
                      }
                    }
                    """,
                path: "Controls/ViewBorder.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "view border a grouped list",
                source: "struct Card: View {\n  var body: some View { List { Text(\"A\") }.listStyle(.insetGrouped) }\n}",
                path: "Controls/ViewBorderNone.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.SwiftUI.observe(
            .viewBorder,
            identifier: "view border",
            citation: "D10",
            statement: "A view draws no line around its content: the system's containers set things apart.",
            message: "Fix: a `List`, a `Form` or a `GroupBox` in place of `.border` and `.stroke`."
        )
    )

    public static let `row identity` = Lint.Rule(
        id: "row identity",
        default: .warning,
        controls: [
            .init(
                id: "row identity self and a tag",
                source: """
                    struct Shelf: View {
                      var body: some View {
                        ForEach(store.titles, id: \\.self) { title in Text(title) }
                        ForEach(store.books) { book in Text(book.title).tag(book.title) }
                      }
                    }
                    """,
                path: "Controls/RowIdentity.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "row identity the row's id",
                source: """
                    struct Shelf: View {
                      var body: some View {
                        ForEach(store.books) { book in Text(book.title).tag(book.id) }
                      }
                    }
                    """,
                path: "Controls/RowIdentityID.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.SwiftUI.observe(
            .rowIdentity,
            identifier: "row identity",
            citation: "S5",
            statement: "A row is known by its element's `id`: no `ForEach(…, id: \\.self)`, and a row's `.tag` is its "
                + "element's `id`.",
            message: "Fix: make the element `Identifiable`, and tag the row with `.id`."
        )
    )
}
