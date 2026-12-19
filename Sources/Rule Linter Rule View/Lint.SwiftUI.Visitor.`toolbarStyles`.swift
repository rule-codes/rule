internal import Lint
internal import SwiftSyntax

extension Lint.SwiftUI.Visitor {
    static let toolbarStyles: Swift::Set<Swift::String> = ["glassEffect", "background", "tint", "frame", "offset", "opacity"]

    func extra(_ node: FunctionCallExprSyntax, member: MemberAccessExprSyntax) {
        let name = member.declName.baseName.text
        let arguments = Swift::Array(node.arguments)
        if name == "animation", let argument = arguments.first(where: { $0.label == nil })?.expression,
            Lint.SwiftUI.Expression.isBinding(member.base) || Self.isObserving(member.base), !Self.isDefault(argument)
        {
            hit(node, .animationCurve, "`.animation(\(argument.trimmedDescription))`")
        }
        if Self.toolbarStyles.contains(name), Lint.SwiftUI.Expression.isInsideToolbar(node) {
            hit(node, .toolbarItemStyle, "`.\(name)` on a toolbar item")
        }
        if name == "border" || name == "stroke" {
            hit(node, .viewBorder, "`.\(name)(…)`")
        }
        if name == "tag", let argument = arguments.first?.expression, Self.isInside(node, call: "ForEach"),
            !(argument.trimmedDescription == "id" || argument.trimmedDescription.hasSuffix(".id"))
        {
            hit(node, .rowIdentity, "`.tag(\(argument.trimmedDescription))` in a `ForEach` row")
        }
        if name == "toolbar", let content = node.trailingClosure ?? arguments.last?.expression.as(ClosureExprSyntax.self) {
            toolbar(content)
        }
    }

    func extra(_ node: FunctionCallExprSyntax, named name: Swift::String) {
        if name == "ForEach", let id = node.arguments.first(where: { $0.label?.text == "id" }),
            id.expression.trimmedDescription == "\\.self"
        {
            hit(node, .rowIdentity, "`ForEach(…, id: \\.self)`")
        }
        guard Lint.SwiftUI.Expression.isInsideToolbar(node) else { return }
        if name == "EmptyView" {
            hit(node, .toolbarItemStyle, "`EmptyView()` as a toolbar item")
        }
        if name == "Label" || name == "Text" || name == "Button",
            let first = node.arguments.first, first.label == nil,
            let literal = first.expression.as(StringLiteralExprSyntax.self), literal.segments.trimmedDescription.isEmpty
        {
            hit(node, .toolbarItemStyle, "an empty `\(name)` as a toolbar item")
        }
    }

    func withAnimation(_ node: FunctionCallExprSyntax) {
        guard let argument = node.arguments.first(where: { $0.label == nil })?.expression,
            !argument.is(ClosureExprSyntax.self), !Self.isDefault(argument)
        else { return }
        hit(node, .animationCurve, "`withAnimation(\(argument.trimmedDescription))`")
    }

    func toolbar(_ content: ClosureExprSyntax) {
        let reader = ToolbarReader(viewMode: .sourceAccurate)
        reader.walk(content)
        for condition in reader.conditions {
            hit(condition, .toolbarCondition, "`\(condition.trimmedDescription)` in a toolbar builder")
        }
        var seen: Swift::Set<Swift::String> = []
        for symbol in reader.symbols {
            if symbol.name.hasSuffix(".circle") || symbol.name.contains(".circle.") {
                hit(symbol.node, .toolbarSymbol, "the `.circle` symbol `\(symbol.name)`")
            }
            if symbol.name.hasPrefix("ellipsis"), !symbol.overflow {
                hit(symbol.node, .toolbarSymbol, "`\(symbol.name)` outside an overflow menu")
            }
            if !seen.insert(symbol.name).inserted {
                hit(symbol.node, .toolbarSymbol, "`\(symbol.name)` a second time in one toolbar")
            }
        }
        for image in reader.untitled {
            hit(image, .toolbarSymbol, "`\(image.trimmedDescription)` with no title")
        }
    }

    static func isDefault(_ expression: ExprSyntax) -> Swift::Bool {
        [".default", "Animation.default", ".default()"].contains(expression.trimmedDescription)
    }

    static func isObserving(_ expression: ExprSyntax?) -> Swift::Bool {
        var current = expression
        while let call = current?.as(FunctionCallExprSyntax.self) {
            if Lint.SwiftUI.Expression.name(of: call.calledExpression) == "Observing" { return true }
            current = call.calledExpression.as(MemberAccessExprSyntax.self)?.base
        }
        return false
    }

    static func isInside(_ node: some SyntaxProtocol, call name: Swift::String) -> Swift::Bool {
        var current = Syntax(node).parent
        while let ancestor = current {
            if ancestor.is(DeclSyntax.self), !ancestor.is(VariableDeclSyntax.self) { return false }
            if let call = ancestor.as(FunctionCallExprSyntax.self),
                Lint.SwiftUI.Expression.name(of: call.calledExpression) == name
            {
                return true
            }
            current = ancestor.parent
        }
        return false
    }
}

final class ToolbarReader: SyntaxVisitor {
    var conditions: [Syntax] = []
    var symbols: [(node: Syntax, name: Swift::String, overflow: Swift::Bool)] = []
    var untitled: [FunctionCallExprSyntax] = []

    override func visit(_ node: OptionalBindingConditionSyntax) -> SyntaxVisitorContinueKind {
        conditions.append(Syntax(node))
        return .visitChildren
    }

    override func visit(_ node: InfixOperatorExprSyntax) -> SyntaxVisitorContinueKind {
        let operation = node.operator.trimmedDescription
        if operation == "==" || operation == "!=",
            node.rightOperand.is(NilLiteralExprSyntax.self) || node.leftOperand.is(NilLiteralExprSyntax.self)
        {
            conditions.append(Syntax(node))
        }
        return .visitChildren
    }

    override func visit(_ node: SequenceExprSyntax) -> SyntaxVisitorContinueKind {
        let elements = Swift::Array(node.elements)
        for (index, element) in elements.enumerated() {
            guard let operation = element.as(BinaryOperatorExprSyntax.self)?.operator.text, operation == "==" || operation == "!="
            else { continue }
            let left = index > 0 ? elements[index - 1] : nil
            let right = index + 1 < elements.count ? elements[index + 1] : nil
            if left?.is(NilLiteralExprSyntax.self) == true || right?.is(NilLiteralExprSyntax.self) == true {
                conditions.append(Syntax(node))
            }
        }
        return .visitChildren
    }

    override func visit(_ node: LabeledExprSyntax) -> SyntaxVisitorContinueKind {
        guard let label = node.label?.text, label == "systemImage" || label == "systemName",
            let literal = node.expression.as(StringLiteralExprSyntax.self)
        else { return .visitChildren }
        let overflow = Lint.SwiftUI.Visitor.isInside(node, call: "Menu")
        symbols.append((Syntax(node), literal.segments.trimmedDescription, overflow))
        if label == "systemName", let image = node.parent?.parent?.as(FunctionCallExprSyntax.self),
            Lint.SwiftUI.Expression.name(of: image.calledExpression) == "Image",
            !Lint.SwiftUI.Visitor.isInside(image, call: "Label")
        {
            untitled.append(image)
        }
        return .visitChildren
    }
}
