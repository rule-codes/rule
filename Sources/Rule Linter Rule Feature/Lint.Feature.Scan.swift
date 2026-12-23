#if Command
    package import Lint
    package import Lint_Place
    package import Lint_Rule_Scope
    internal import Rule_Linter_Rule_View
    package import SwiftSyntax

    extension Lint.Feature {

        package struct Scan {

            let index: Lint.Rule.Scope.Index
            let target: Swift::Bool
            let computed: Swift::Set<Swift::String>
            package private(set) var hits: [Hit] = []

            package init(
                tree: SourceFileSyntax,
                index: Lint.Rule.Scope.Index,
                target: Swift::Bool,
                computed: Swift::Set<Swift::String> = []
            ) {
                self.index = index
                self.target = target
                self.computed = computed
                Lint.Syntax.walk(in: tree) { node in
                    if let node = node.as(PatternBindingSyntax.self) {
                        visit(node)
                    } else if let node = node.as(ImportDeclSyntax.self) {
                        visit(node)
                    } else if let node = node.as(FunctionCallExprSyntax.self) {
                        visit(node)
                    } else if let node = node.as(DeclReferenceExprSyntax.self) {
                        visit(node)
                    } else if let node = node.as(IdentifierTypeSyntax.self) {
                        visit(node)
                    } else if let node = node.as(AttributeSyntax.self) {
                        visit(node)
                    } else if let node = node.as(MemberAccessExprSyntax.self) {
                        visit(node)
                    }
                    return .visitChildren
                }
            }

            static let algorithms: Swift::Set<Swift::String> = [
                "filter", "compactMap", "sorted", "reduce", "reversed", "partitioned", "grouped",
            ]

            static let searches: Swift::Set<Swift::String> = ["first", "last", "contains", "firstIndex", "allSatisfy", "min", "max"]

            private mutating func visit(_ node: PatternBindingSyntax) {
                guard Lint.Feature.Computed.isComputed(node), Lint.Feature.Computed.isInState(node),
                    let block = node.accessorBlock, let name = node.pattern.as(IdentifierPatternSyntax.self)?.identifier.text
                else { return }
                let builds = block.tokens(viewMode: .sourceAccurate).contains { token in
                    guard case .identifier(let word) = token.tokenKind,
                        token.previousToken(viewMode: .sourceAccurate)?.tokenKind == .period
                    else { return token.text == "Dictionary" && token.nextToken(viewMode: .sourceAccurate)?.tokenKind == .leftParen }
                    if Self.algorithms.contains(word) { return true }
                    guard Self.searches.contains(word) else { return false }
                    let next = token.nextToken(viewMode: .sourceAccurate)
                    return next?.tokenKind == .leftBrace || next?.nextToken(viewMode: .sourceAccurate)?.text == "where"
                }
                if builds {
                    hit(node, .derivedState, "computed `\(name)` on a feature's `State` builds a collection")
                }
            }

            private mutating func visit(_ node: ImportDeclSyntax) {
                if node.path.trimmedDescription == "ComposableArchitecture1" {
                    hit(node, .composableArchitecture1, "`import ComposableArchitecture1`")
                }
            }

            func inScope(_ node: Syntax) -> Swift::Bool {
                target || sequence(first: node, next: \.parent).contains(where: isFrame)
            }

            mutating func hit(_ node: some SyntaxProtocol, _ kind: Kind, _ detail: Swift::String) {
                guard inScope(Syntax(node)) else { return }
                hits.append(Hit(node: Syntax(node), kind: kind, detail: detail))
            }

            func isFrame(_ node: Syntax) -> Swift::Bool {
                guard let declared = Lint.Scope.Declaration.implementation(node) else { return false }
                let extending = node.is(ExtensionDeclSyntax.self)
                let name = Lint.Scope.Declaration.qualified(type: node) ?? ""
                let state = name.hasSuffix(".State") ? Swift::String(name.dropLast(".State".count)) : nil
                return Lint.Rule.Scope.Index.attributed(declared.attributes, ["Feature", "InterfaceFeature"])
                    || (extending && Lint.Rule.Scope.Index.matches(name, in: index.features))
                    || (extending && state.map { Lint.Rule.Scope.Index.matches($0, in: index.features) } == true)
            }

            private mutating func visit(_ node: FunctionCallExprSyntax) {
                if let member = node.calledExpression.as(MemberAccessExprSyntax.self), member.declName.baseName.text == "onChange",
                    let of = node.arguments.first(where: { $0.label?.text == "of" })
                {
                    if let name = Self.storePath(of.expression).first, computed.contains(name) {
                        hit(member.declName, .changeOfComputed, "`onChange(of: \(of.expression.trimmedDescription))` observes the computed `\(name)`")
                    }
                }
                if Lint.SwiftUI.Expression.name(of: node.calledExpression) == "Reduce" {
                    hit(node, .composableArchitecture1, "`Reduce { }`")
                }
                if Lint.SwiftUI.Expression.isWithAnimation(node) {
                    hit(node, .withAnimation, "`withAnimation` call")
                }
                if Lint.SwiftUI.Expression.name(of: node.calledExpression) == "Observing", !Self.animated(node) {
                    hit(node, .observingUnanimated, "`Observing(…)` without `.animation()`")
                }
                if Self.isPlainModify(node), Self.followsAwait(node) {
                    hit(node, .unlandedModify, "`store.modify { }` after an `await` in `store.addTask`")
                }
            }

            static func animated(_ observing: FunctionCallExprSyntax) -> Swift::Bool {
                var current = Syntax(observing)
                while let member = current.parent?.as(MemberAccessExprSyntax.self), member.base?.id == current.id,
                    let call = member.parent?.as(FunctionCallExprSyntax.self)
                {
                    if member.declName.baseName.text == "animation" { return true }
                    current = Syntax(call)
                }
                return false
            }

            static func isPlainModify(_ call: FunctionCallExprSyntax) -> Swift::Bool {
                guard let member = call.calledExpression.as(MemberAccessExprSyntax.self),
                    member.declName.baseName.text == "modify",
                    let base = member.base?.trimmedDescription, base == "store" || base == "self.store"
                else { return false }
                return !call.arguments.contains { argument in
                    argument.label?.text == "animation"
                        || (argument.label == nil && !argument.expression.is(ClosureExprSyntax.self))
                }
            }

            static func followsAwait(_ call: FunctionCallExprSyntax) -> Swift::Bool {
                var current = call.parent
                while let node = current {
                    if let closure = node.as(ClosureExprSyntax.self), isAddTaskBody(closure) {
                        let start = call.positionAfterSkippingLeadingTrivia
                        return closure.statements.tokens(viewMode: .sourceAccurate).contains { token in
                            token.tokenKind == .keyword(.await) && token.positionAfterSkippingLeadingTrivia < start
                        }
                    }
                    current = node.parent
                }
                return false
            }

            static func isAddTaskBody(_ closure: ClosureExprSyntax) -> Swift::Bool {
                var node = closure.parent
                if node?.is(LabeledExprSyntax.self) == true { node = node?.parent?.parent }
                guard let call = node?.as(FunctionCallExprSyntax.self),
                    let member = call.calledExpression.as(MemberAccessExprSyntax.self)
                else { return false }
                return member.declName.baseName.text == "addTask"
            }

            static func storePath(_ expression: ExprSyntax) -> [Swift::String] {
                var names: [Swift::String] = []
                var current: ExprSyntax? = expression
                while let node = current {
                    if let member = node.as(MemberAccessExprSyntax.self) {
                        names.insert(member.declName.baseName.text, at: 0)
                        current = member.base
                    } else if let optional = node.as(OptionalChainingExprSyntax.self) {
                        current = optional.expression
                    } else if let reference = node.as(DeclReferenceExprSyntax.self) {
                        return reference.baseName.text == "store" ? names : []
                    } else {
                        return []
                    }
                }
                return []
            }

            private mutating func visit(_ node: DeclReferenceExprSyntax) {
                if node.baseName.text == "UserDefaults" {
                    hit(node, .userDefaults, "`UserDefaults`")
                }
                if ["UIDevice", "userInterfaceIdiom"].contains(node.baseName.text) {
                    hit(node, .deviceCheck, "`\(node.baseName.text)`")
                }
                if node.baseName.text == "ViewStore" {
                    hit(node, .composableArchitecture1, "`ViewStore`")
                }
            }

            private mutating func visit(_ node: IdentifierTypeSyntax) {
                if node.name.text == "UserDefaults" {
                    hit(node, .userDefaults, "`UserDefaults`")
                }
                if ["ViewStore", "ViewStoreOf"].contains(node.name.text) {
                    hit(node, .composableArchitecture1, "`\(node.name.text)`")
                }
                if node.name.text == "UIDevice" {
                    hit(node, .deviceCheck, "`UIDevice`")
                }
            }

            private mutating func visit(_ node: AttributeSyntax) {
                let attribute = Lint.Scope.Declaration.leaf(node.attributeName)
                if attribute == "AppStorage" {
                    hit(node, .userDefaults, "`@AppStorage`")
                }
                if ["Reducer", "ObservableState"].contains(attribute) {
                    hit(node, .composableArchitecture1, "`@\(attribute)`")
                }
            }

            private mutating func visit(_ node: MemberAccessExprSyntax) {
                if node.declName.baseName.text == "appStorage" {
                    hit(node, .userDefaults, "`.appStorage` key")
                }
                if node.declName.baseName.text == "main", node.base?.trimmedDescription == "UIScreen" {
                    hit(node, .deviceCheck, "`UIScreen.main`")
                }
            }
        }
    }
#endif
