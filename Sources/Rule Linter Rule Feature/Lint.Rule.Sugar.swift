#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {

        public static let `method sugar` = Lint.Rule(.`method sugar`, suppression: .next) { source in
            guard Lint.Rule.Sugar.isCore(source.path) else { return [] }
            return Lint.Rule.Sugar.members(in: source.tree, index: source.index).map { member in
                Lint.Rule.Site(at: member.position, found: "`\(member.name)` holds logic in a method or computed property of a core target.")
            }
        }
    }

    extension Lint.Rule {

        public enum Sugar {}
    }

    extension Lint.Rule.Sugar {

        static func isCore(_ path: Lint.Source.Path) -> Swift::Bool {
            guard !Lint.Scope.Target.isTest(path), let target = Lint.Scope.Target.name(of: path) else { return false }
            let role = target.split(separator: " ").last.map(Swift::String.init) ?? target
            return !["Feature", "SwiftUI", "App", "Server"].contains(role)
        }

        static func members(in tree: SourceFileSyntax, index: Lint.Source.Index) -> [Member] {
            Self.collect(in: tree).filter { Self.isLoadBearing($0, index: index) }
        }

        static func isLoadBearing(_ member: Member, index: Lint.Source.Index) -> Swift::Bool {
            guard let owner = Self.owner(of: member.declaration), !Self.isExempt(member) else { return false }
            if let body = member.body, Self.isSugar(body, property: member.isProperty) { return false }
            if Self.buildsStatement(member, owner: owner) { return false }
            switch owner {
            case .actor, .protocol:
                return false

            case .extension(let type, let named), .type(let type, let named):
                if Self.isProtocol(type, index: index, file: member.declaration.root) { return false }
                if Self.leaf(type) == "Coordinator" { return false }
                if index.protocols(reachableFrom: type).contains("Actor") { return false }
                if index.witnesses(requirement: member.name, on: type) { return false }
                let conformances = Swift::Set(named).union(index.conformances[type] ?? [])
                return !conformances.contains { Self.isWitness(member.name, of: $0, index: index) }
            }
        }

        static func buildsStatement(_ member: Member, owner: Owner) -> Swift::Bool {
            guard let body = member.body, body.count == 1 else { return false }
            let returned: Swift::String? =
                if let function = member.declaration.as(FunctionDeclSyntax.self) {
                    function.signature.returnClause?.type.trimmedDescription
                } else if let variable = member.declaration.as(VariableDeclSyntax.self) {
                    variable.bindings.first?.typeAnnotation?.type.trimmedDescription
                } else {
                    nil
                }
            guard let returned else { return false }
            if returned.contains("SQL.") { return true }
            if case .extension(let type, _) = owner, type.hasPrefix("SQL."), returned == "Self" { return true }
            return false
        }

        static func isSugar(_ items: CodeBlockItemListSyntax, property: Swift::Bool) -> Swift::Bool {
            guard items.count == 1, let item = items.first else { return false }
            let expression: ExprSyntax? =
                if let statement = item.item.as(ReturnStmtSyntax.self) {
                    statement.expression
                } else {
                    item.item.as(ExprSyntax.self)
                }
            guard var expression else { return false }
            if let subscripted = expression.as(SubscriptCallExprSyntax.self) {
                return subscripted.calledExpression.trimmedDescription == "self"
            }
            while true {
                if let wrapped = expression.as(TryExprSyntax.self) {
                    expression = wrapped.expression
                } else if let wrapped = expression.as(AwaitExprSyntax.self) {
                    expression = wrapped.expression
                } else {
                    break
                }
            }
            guard let call = expression.as(FunctionCallExprSyntax.self),
                property ? Self.isInitializer(call.calledExpression) : Self.isStaticOrInitializer(call.calledExpression)
            else {
                return false
            }
            return call.arguments.contains { argument in
                let text = argument.expression.trimmedDescription
                return text == "self" || text == "&self"
            }
        }

        static func isStaticOrInitializer(_ callee: ExprSyntax) -> Swift::Bool {
            if let member = callee.as(MemberAccessExprSyntax.self) {
                guard let base = member.base else { return member.declName.baseName.text == "init" }
                return Self.isType(base.trimmedDescription)
            }
            if let reference = callee.as(DeclReferenceExprSyntax.self) {
                return Self.isType(reference.baseName.text)
            }
            if let specialized = callee.as(GenericSpecializationExprSyntax.self) {
                return Self.isStaticOrInitializer(specialized.expression)
            }
            return false
        }

        static func isInitializer(_ callee: ExprSyntax) -> Swift::Bool {
            if let member = callee.as(MemberAccessExprSyntax.self) {
                let name = member.declName.baseName.text
                return name == "init" || Self.isType(name)
            }
            if let reference = callee.as(DeclReferenceExprSyntax.self) {
                return Self.isType(reference.baseName.text)
            }
            if let specialized = callee.as(GenericSpecializationExprSyntax.self) {
                return Self.isInitializer(specialized.expression)
            }
            return false
        }

        static func isType(_ text: Swift::String) -> Swift::Bool {
            guard let leaf = text.split(separator: ".").last, let first = leaf.first else { return false }
            return first.isUppercase || leaf == "Self"
        }

        static let markers: Swift::Set<Swift::String> = [
            "Sendable", "Equatable", "Comparable", "CaseIterable", "BitwiseCopyable",
            "Copyable", "Escapable", "Error", "SendableMetatype", "NSObject",
            "String", "Character", "Int", "Int8", "Int16", "Int32", "Int64", "UInt", "UInt8", "UInt16", "UInt32",
            "UInt64", "Double", "Float",
        ]

        static let witnesses: [Swift::String: Swift::Set<Swift::String>] = [
            "Identifiable": ["id"],
            "Hashable": ["hash", "hashValue"],
            "Encodable": ["encode"],
            "Decodable": [],
            "Codable": ["encode"],
            "RawRepresentable": ["rawValue"],
            "CustomStringConvertible": ["description"],
            "CustomDebugStringConvertible": ["debugDescription"],
            "LosslessStringConvertible": ["description"],
            "LocalizedError": ["errorDescription", "failureReason", "recoverySuggestion", "helpAnchor"],
            "OptionSet": [],
            "Sequence": ["makeIterator"],
            "IteratorProtocol": ["next"],
            "AsyncSequence": ["makeAsyncIterator"],
            "AsyncIteratorProtocol": ["next"],
            "View": ["body"],
            "App": ["body"],
            "Scene": ["body"],
            "Commands": ["body"],
            "ToolbarContent": ["body"],
            "ViewModifier": ["body"],
            "ButtonStyle": ["makeBody"],
            "PrimitiveButtonStyle": ["makeBody"],
            "ToggleStyle": ["makeBody"],
            "LabelStyle": ["makeBody"],
            "DisclosureGroupStyle": ["makeBody"],
            "GroupBoxStyle": ["makeBody"],
            "MenuStyle": ["makeBody"],
            "ProgressViewStyle": ["makeBody"],
            "Layout": ["sizeThatFits", "placeSubviews", "makeCache", "updateCache", "spacing", "explicitAlignment"],
        ]

        static func isProtocol(_ type: Swift::String, index: Lint.Source.Index, file: Syntax) -> Swift::Bool {
            let leaf = Self.leaf(type)
            if index.requirements[type] != nil || index.requirements[leaf] != nil { return true }
            guard let file = file.as(SourceFileSyntax.self) else { return false }
            let protocols = Self.protocols(in: file)
            return protocols.contains(type) || protocols.contains(leaf)
        }

        static func isWitness(
            _ name: Swift::String,
            of conformance: Swift::String,
            index: Lint.Source.Index,
            asked: Swift::Set<Swift::String> = []
        ) -> Swift::Bool {
            let leaf = Self.leaf(conformance)
            if Self.markers.contains(leaf) { return false }
            if let names = Self.witnesses[leaf] { return names.contains(name) }
            guard let names = index.requirements[conformance] else { return true }
            let asked = asked.union([conformance])
            return names.contains(name)
                || Self.parents(of: conformance, index: index).contains {
                    !asked.contains($0) && Self.isWitness(name, of: $0, index: index, asked: asked)
                }
        }

        static func parents(of conformance: Swift::String, index: Lint.Source.Index) -> Swift::Set<Swift::String> {
            if let written = index.refinements[conformance], conformance.contains(".") { return written }
            let leaves = index.conformances[conformance] ?? []
            guard leaves.contains(conformance) else { return leaves }
            let written = index.refinements.filter { Self.leaf($0.key) == conformance }.values
                .reduce(into: Swift::Set<Swift::String>()) { $0.formUnion($1) }
            return leaves.subtracting([conformance]).union(written)
        }

        static func isExempt(_ member: Member) -> Swift::Bool {
            let modifiers = Swift::Set(member.modifiers.map(\.name.text))
            if !modifiers.isDisjoint(with: ["static", "class", "override"]) { return true }
            return member.attributes.contains { element in
                guard case .attribute(let attribute) = element else { return false }
                let name = attribute.attributeName.trimmedDescription
                return name == "objc" || name == "IBAction" || name == "Test" || name == "Testing.Test"
            }
        }

        static func owner(of declaration: Syntax) -> Owner? {
            guard let members = declaration.parent?.parent?.as(MemberBlockItemListSyntax.self),
                let owner = members.parent?.parent
            else { return nil }
            if owner.is(ActorDeclSyntax.self) { return .actor }
            if owner.is(ProtocolDeclSyntax.self) { return .protocol }
            if let node = owner.as(ExtensionDeclSyntax.self) {
                return .extension(node.extendedType.trimmedDescription, named: Self.conformances(node.inheritanceClause))
            }
            if let node = Lint.Scope.Declaration.nominal(owner) {
                return .type(node.name.text, named: Self.conformances(node.inheritanceClause))
            }
            return nil
        }

        static func protocols(in file: SourceFileSyntax) -> Swift::Set<Swift::String> {
            Swift::Set(
                file.tokens(viewMode: .sourceAccurate).compactMap { token in
                    token.parent?.as(ProtocolDeclSyntax.self).flatMap { $0.name == token ? token.text : nil }
                }
            )
        }

        static func conformances(_ clause: InheritanceClauseSyntax?) -> [Swift::String] {
            clause?.inheritedTypes.map { Self.leaf($0.type.trimmedDescription) } ?? []
        }

        static func leaf(_ type: Swift::String) -> Swift::String {
            type.split(separator: ".").last.map(Swift::String.init) ?? type
        }

        static func getter(_ block: AccessorBlockSyntax) -> CodeBlockItemListSyntax?? {
            switch block.accessors {
            case .getter(let items):
                return .some(items)

            case .accessors(let accessors):
                let kinds = accessors.map(\.accessorSpecifier.tokenKind)
                guard kinds.contains(.keyword(.get)) || kinds.contains(.keyword(.set)) else { return nil }
                return .some(accessors.first { $0.accessorSpecifier.tokenKind == .keyword(.get) }?.body?.statements)
            }
        }

    }
#endif
