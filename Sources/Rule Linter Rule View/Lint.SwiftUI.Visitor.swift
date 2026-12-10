public import Lint
public import Linter_Rule_Scope
public import SwiftSyntax

extension Lint.SwiftUI {

    public final class Visitor: SyntaxVisitor {

        public static let sequences: Swift::Set<Swift::String> = [
            "filter", "sorted", "sort", "reduce", "map", "compactMap", "flatMap", "min", "max",
            "allSatisfy",
        ]

        public static let predicates: Swift::Set<Swift::String> = [
            "first", "last", "contains",
        ]

        public static let lifecycles: Swift::Set<Swift::String> = [
            "task", "onAppear", "onDisappear", "onChange", "onReceive",
        ]

        public static let wrappers: Swift::Set<Swift::String> = [
            "State", "StateObject", "ObservedObject", "AppStorage", "SceneStorage", "FetchAll", "FetchOne", "Fetch",
        ]

        public static let services: Swift::Set<Swift::String> = [
            "UserDefaults", "FileManager",
        ]

        public static let bases: Swift::Set<Swift::String> = [
            "store", "self.store", "_store", "$store",
        ]

        let index: Lint.Scope.Index
        var frames: [Swift::Bool] = []
        var representable: [Swift::Bool] = []
        public var hits: [Hit] = []

        public init(index: Lint.Scope.Index) {
            self.index = index
            super.init(viewMode: .sourceAccurate)
        }

        var inScope: Swift::Bool {
            (frames.last ?? false) && !representable.contains(true)
        }

        func hit(_ node: some SyntaxProtocol, _ kind: Kind, _ detail: Swift::String) {
            guard inScope else { return }
            hits.append(Hit(node: Syntax(node), kind: kind, detail: detail))
        }

        func enter(
            _ node: some DeclSyntaxProtocol,
            inheritance: InheritanceClauseSyntax?,
            extending: Swift::Bool
        ) {
            let name = Lint.Scope.Declaration.qualified(type: Syntax(node)) ?? ""
            let isView =
                Lint.Scope.Index.conforms(inheritance, to: Lint.Scope.Index.protocols.view)
                || Lint.Scope.Index.matches(name, in: index.views)
            let isRepresentable =
                Lint.Scope.Index.conforms(inheritance, to: Lint.Scope.Index.protocols.representable)
                || (extending && Lint.Scope.Index.matches(name, in: index.representables))
            frames.append(isView)
            representable.append(isRepresentable)
        }

        func leave() {
            frames.removeLast()
            representable.removeLast()
        }

        override public func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
            enter(node, inheritance: node.inheritanceClause, extending: false)
            return .visitChildren
        }

        override public func visitPost(_ node: StructDeclSyntax) { leave() }

        override public func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
            enter(node, inheritance: node.inheritanceClause, extending: false)
            return .visitChildren
        }

        override public func visitPost(_ node: ClassDeclSyntax) { leave() }

        override public func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
            enter(node, inheritance: node.inheritanceClause, extending: false)
            return .visitChildren
        }

        override public func visitPost(_ node: EnumDeclSyntax) { leave() }

        override public func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
            enter(node, inheritance: node.inheritanceClause, extending: false)
            return .visitChildren
        }

        override public func visitPost(_ node: ActorDeclSyntax) { leave() }

        override public func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
            frames.append(false)
            representable.append(false)
            return .visitChildren
        }

        override public func visitPost(_ node: ProtocolDeclSyntax) { leave() }

        override public func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
            enter(node, inheritance: node.inheritanceClause, extending: true)
            return .visitChildren
        }

        override public func visitPost(_ node: ExtensionDeclSyntax) { leave() }

        override public func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            guard inScope else { return .visitChildren }
            if Lint.SwiftUI.Expression.isWithAnimation(node) {
                withAnimation(node)
                if !Lint.SwiftUI.Expression.animates(node) {
                    hit(node, .withAnimation, "`withAnimation` call")
                }
                return .visitChildren
            }
            let callee = node.calledExpression
            if let name = Lint.SwiftUI.Expression.name(of: callee) {
                call(node, named: name)
            } else if callee.is(DictionaryExprSyntax.self) {
                hit(node, .viewLogic, "Dictionary construction")
            } else if let member = callee.as(MemberAccessExprSyntax.self) {
                method(node, member: member)
            }
            return .visitChildren
        }

        func call(_ node: FunctionCallExprSyntax, named name: Swift::String) {
            extra(node, named: name)
            let empty = node.arguments.isEmpty && node.trailingClosure == nil
            if name == "ForEach" { reread(node) }
            switch name {
            case "Task":
                hit(node, .viewLogic, "`Task { }`")

            case "Set", "Dictionary":
                hit(node, .viewLogic, "\(name) construction")

            case "Date" where empty, "UUID" where empty:
                hit(node, .viewLogic, "`\(name)()`")

            case "Store", "StoreOf":
                hit(node, .viewLogic, "`Store(` initialisation")

            default:
                break
            }
        }

        func method(_ node: FunctionCallExprSyntax, member: MemberAccessExprSyntax) {
            extra(node, member: member)
            let name = member.declName.baseName.text
            let arguments = Swift::Array(node.arguments)
            let closure = node.trailingClosure != nil
            if name == "animation" {
                if Lint.SwiftUI.Expression.isBinding(member.base), arguments.count <= 1, !closure {
                    if !Lint.SwiftUI.Expression.isStoreBinding(member.base) {
                        hit(node, .animationModifier, "`Binding.animation(_:)` on a binding not rooted at `$store`")
                    }
                } else if !closure, arguments.count == 1, arguments[0].label == nil {
                    hit(node, .animationModifier, "`.animation(_:)`")
                } else if !closure, arguments.count == 2, arguments[1].label?.text == "value" {
                    hit(node, .animationModifier, "`.animation(_:value:)`")
                } else if closure || arguments.last?.label?.text == "body" {
                    hit(node, .animationModifier, "`.animation(_:body:)`")
                }
                return
            }
            if name == "send", let base = member.base?.trimmedDescription, base == "store" || base == "self.store",
                !Lint.SwiftUI.Expression.isInsideWithAnimation(node)
            {
                hit(node, .unanimatedSend, "`store.send(…)` outside `withAnimation`")
                return
            }
            if name == "toolbar", arguments.first?.label?.text == "id" {
                hit(node, .toolbarIdentity, "`.toolbar(id:)`")
            }
            if name == "id", Self.chain(of: node).contains("toolbar") {
                hit(node, .toolbarIdentity, "`.id` on a view that declares `.toolbar`")
            }
            if name == "open", let base = member.base?.trimmedDescription,
                base == "UIApplication.shared" || base == "NSWorkspace.shared"
            {
                hit(node, .viewLogic, "`\(base).open`")
                return
            }
            if name == "id", !closure, arguments.count == 1, arguments[0].label == nil {
                if !Lint.SwiftUI.Expression.isStable(arguments[0].expression) {
                    hit(node, .stateIdentity, "`.id(\(arguments[0].expression.trimmedDescription))`")
                }
                return
            }
            if name == "hidden", !closure, arguments.isEmpty {
                if Lint.SwiftUI.Expression.isInsideToolbar(node) {
                    hit(node, .toolbarHidden, "`.hidden()` in a toolbar builder")
                }
                return
            }
            if Self.sequences.contains(name) {
                hit(node, .viewLogic, "`\(name)` call")
                return
            }
            if Self.predicates.contains(name) {
                if arguments.first?.label?.text == "where" || (arguments.isEmpty && closure) {
                    hit(node, .viewLogic, "`\(name)(where:)` call")
                }
                return
            }
            if Self.lifecycles.contains(name) {
                hit(node, .viewLogic, "`.\(name)` modifier")
                return
            }
            if name == "detached", member.base?.trimmedDescription == "Task" {
                hit(node, .viewLogic, "`Task.detached { }`")
            }
        }

        func reread(_ node: FunctionCallExprSyntax) {
            guard let data = node.arguments.first(where: { $0.label == nil })?.expression.trimmedDescription,
                data.hasPrefix("store.") || data.hasPrefix("self.store."),
                let content = node.trailingClosure ?? node.arguments.last?.expression.as(ClosureExprSyntax.self)
            else { return }
            let reads = Reads(data)
            reads.walk(content)
            for read in reads.found { hit(read, .collectionReread, "`\(data)` read again inside `ForEach(\(data))`") }
        }

        final class Reads: SyntaxVisitor {
            let data: Swift::String
            var found: [MemberAccessExprSyntax] = []
            init(_ data: Swift::String) {
                self.data = data
                super.init(viewMode: .sourceAccurate)
            }
            override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
                if node.trimmedDescription == data {
                    found.append(node)
                    return .skipChildren
                }
                return .visitChildren
            }
        }

        static func chain(of call: FunctionCallExprSyntax) -> Swift::Set<Swift::String> {
            var names: Swift::Set<Swift::String> = []
            var current: ExprSyntax? = call.calledExpression.as(MemberAccessExprSyntax.self)?.base
            while let inner = current?.as(FunctionCallExprSyntax.self),
                let member = inner.calledExpression.as(MemberAccessExprSyntax.self)
            {
                names.insert(member.declName.baseName.text)
                current = member.base
            }
            var outer = Syntax(call)
            while let member = outer.parent?.as(MemberAccessExprSyntax.self), member.base?.id == outer.id,
                let applied = member.parent?.as(FunctionCallExprSyntax.self)
            {
                names.insert(member.declName.baseName.text)
                outer = Syntax(applied)
            }
            return names
        }

        override public func visit(_ node: KeyPathExprSyntax) -> SyntaxVisitorContinueKind {
            if node.components.last?.trimmedDescription == ".defaultDatabase" {
                hit(node, .viewState, "`\\.defaultDatabase`")
            }
            return .visitChildren
        }

        override public func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
            guard inScope else { return .visitChildren }
            if node.declName.baseName.text == "navigationBarDrawer" {
                hit(node, .viewLogic, "`.navigationBarDrawer` search placement")
            }
            guard let base = node.base else { return .visitChildren }
            let name = node.declName.baseName.text
            if Lint.SwiftUI.Expression.isOutermostStoreBinding(node), name != "animation" {
                hit(node, .unanimatedBinding, "`\(node.trimmedDescription)` without `.animation()`")
            }
            if name == "modify", Self.bases.contains(base.trimmedDescription) {
                hit(node, .viewLogic, "`store.modify`")
            } else if name == "now", base.trimmedDescription == "Date" {
                hit(node, .viewLogic, "`Date.now`")
            }
            return .visitChildren
        }

        override public func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
            let name = node.baseName.text
            if Self.services.contains(name) {
                hit(node, .viewLogic, "`\(name)`")
            }
            return .visitChildren
        }

        override public func visit(_ node: IdentifierTypeSyntax) -> SyntaxVisitorContinueKind {
            let name = node.name.text
            if Self.services.contains(name) {
                hit(node, .viewLogic, "`\(name)`")
            }
            return .visitChildren
        }

        override public func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
            guard inScope, node.parent?.is(MemberBlockItemSyntax.self) == true else {
                return .visitChildren
            }
            for element in node.attributes {
                guard let attribute = element.as(AttributeSyntax.self) else { continue }
                let wrapper = Lint.Scope.Declaration.leaf(attribute.attributeName)
                if Self.wrappers.contains(wrapper) {
                    hit(attribute, .viewState, "`@\(wrapper)` property")
                }
            }
            let isStatic = node.modifiers.contains {
                $0.name.tokenKind == .keyword(.static) || $0.name.tokenKind == .keyword(.class)
            }
            guard !isStatic else { return .visitChildren }
            for binding in node.bindings {
                let name = binding.pattern.trimmedDescription
                if let annotation = binding.typeAnnotation {
                    if Lint.SwiftUI.Expression.isFunctionType(annotation.type), Self.isStored(binding) {
                        hit(binding, .viewState, "stored closure property `\(name)`")
                        continue
                    }
                    let leaf = Lint.Scope.Declaration.name(type: annotation.type)
                    if Lint.Scope.Index.matches(Self.unwrapped(leaf), in: index.observables) {
                        hit(binding, .viewState, "`@Observable` class property `\(name)`")
                        continue
                    }
                }
                if let value = binding.initializer?.value.as(FunctionCallExprSyntax.self),
                    let callee = Lint.SwiftUI.Expression.name(of: value.calledExpression),
                    Lint.Scope.Index.matches(callee, in: index.observables)
                {
                    hit(binding, .viewState, "`@Observable` class property `\(name)`")
                }
            }
            return .visitChildren
        }

        static func unwrapped(_ name: Swift::String) -> Swift::String {
            var name = name
            while name.hasSuffix("?") || name.hasSuffix("!") { name.removeLast() }
            return name
        }

        static func isStored(_ binding: PatternBindingSyntax) -> Swift::Bool {
            guard let block = binding.accessorBlock else { return true }
            guard let accessors = block.accessors.as(AccessorDeclListSyntax.self) else { return false }
            return accessors.allSatisfy {
                $0.accessorSpecifier.tokenKind == .keyword(.willSet)
                    || $0.accessorSpecifier.tokenKind == .keyword(.didSet)
            }
        }
    }
}
