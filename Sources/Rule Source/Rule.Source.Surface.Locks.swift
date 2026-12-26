#if Command
    internal import Rule
    internal import Rule_Counted
    internal import SwiftSyntax

    extension Rule.Source.Surface {
        struct Locks {
            private var sites: [AbsolutePosition: Swift.String?] = [:]
            private(set) var stored: Swift.Set<Swift.String> = []
        }
    }

    extension Rule.Source.Surface.Locks {
        private static let type = "NSRecursiveLock"

        init(of tree: Syntax) {
            var names: [Swift.String: Swift.Set<Swift.String>] = [:]
            read(tree, names: &names)
            assignments(in: tree, names: names)
        }

        var owners: Swift.Set<Swift.String> { Swift.Set(sites.values.compactMap { $0 }) }

        func site(at position: AbsolutePosition) -> Swift.String?? { sites[position] }

        static func text(of declaration: VariableDeclSyntax, in owner: Swift.String) -> Swift.String {
            "\(owner)|\(Rule.Source.Surface.Walker.normalized(declaration))"
        }

        private mutating func read(_ node: Syntax, names: inout [Swift.String: Swift.Set<Swift.String>]) {
            if let declaration = node.as(VariableDeclSyntax.self) {
                read(declaration, names: &names)
            } else if let call = node.as(FunctionCallExprSyntax.self), Self.makes(call) {
                let position = call.positionAfterSkippingLeadingTrivia
                if sites[position] == nil { sites.updateValue(nil, forKey: position) }
            }
            for child in node.children(viewMode: .sourceAccurate) { read(child, names: &names) }
        }

        private mutating func read(_ declaration: VariableDeclSyntax, names: inout [Swift.String: Swift.Set<Swift.String>]) {
            let owner =
                declaration.parent?.is(MemberBlockItemSyntax.self) == true
                ? Rule.Source.Surface.Conformances.owner(of: Syntax(declaration)) : nil
            var kept = 0
            if let owner, declaration.bindings.contains(where: \.isStored) { stored.insert(Self.text(of: declaration, in: owner)) }
            for binding in declaration.bindings {
                let call = binding.initializer?.value.as(FunctionCallExprSyntax.self)
                let typed = binding.typeAnnotation?.type.tokens(viewMode: .sourceAccurate).contains { $0.text == Self.type } ?? false
                let made = call.map(Self.makes) ?? false
                guard typed || made else { continue }
                let holder = binding.isStored ? owner : nil
                sites.updateValue(holder, forKey: binding.positionAfterSkippingLeadingTrivia)
                if let call, made { sites.updateValue(holder, forKey: call.positionAfterSkippingLeadingTrivia) }
                guard let holder else { continue }
                kept += 1
                if let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text {
                    names[holder, default: []].insert(name)
                }
            }
            let position = declaration.positionAfterSkippingLeadingTrivia
            if kept > 0, kept == declaration.bindings.count {
                sites.updateValue(owner, forKey: position)
            }
        }

        private mutating func assignments(in node: Syntax, names: [Swift.String: Swift.Set<Swift.String>]) {
            if let sequence = node.as(SequenceExprSyntax.self) {
                let elements = Swift.Array(sequence.elements)
                if elements.count == 3, elements[1].is(AssignmentExprSyntax.self),
                    let call = elements[2].as(FunctionCallExprSyntax.self), Self.makes(call),
                    let name = Self.property(elements[0]),
                    let owner = Rule.Source.Surface.Conformances.owner(of: node),
                    names[owner]?.contains(name) == true
                {
                    sites.updateValue(owner, forKey: call.positionAfterSkippingLeadingTrivia)
                }
            }
            for child in node.children(viewMode: .sourceAccurate) { assignments(in: child, names: names) }
        }

        private static func property(_ target: ExprSyntax) -> Swift.String? {
            if let reference = target.as(DeclReferenceExprSyntax.self) { return reference.baseName.text }
            guard let member = target.as(MemberAccessExprSyntax.self),
                member.base?.as(DeclReferenceExprSyntax.self)?.baseName.tokenKind == .keyword(.self)
            else { return nil }
            return member.declName.baseName.text
        }

        private static func makes(_ call: FunctionCallExprSyntax) -> Swift.Bool {
            var callee = call.calledExpression
            if let member = callee.as(MemberAccessExprSyntax.self), member.declName.baseName.text == "init", let base = member.base {
                callee = base
            }
            if let reference = callee.as(DeclReferenceExprSyntax.self) { return reference.baseName.text == type }
            return callee.as(MemberAccessExprSyntax.self)?.declName.baseName.text == type
        }
    }
#endif
