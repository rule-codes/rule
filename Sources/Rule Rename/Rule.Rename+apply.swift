public import Rule_Model
import SwiftParser
import SwiftSyntax

extension Rule.Rename {
    /// A file's text with the sites in it renamed.
    ///
    /// At each site the token the compiler points at must be the old name's base (`popBack` for
    /// `popBack(_:)`, `init` or the type's name for an initializer); it becomes the new name's base. When the new
    /// name has labels (`pop(from:)`), the call or reference there is relabelled: a reference written with its
    /// labels (`ring.popBack(_:)`) takes the new ones, and a call takes them when it writes one argument for
    /// each label, trailing closures included. At a site that is a rewrite, the whole use, from the old name
    /// to the end of its call, becomes the site's text, with `$0`, `$1` … replaced by the arguments as they are
    /// written, trailing closures after the others; where the use is a type written with generic arguments
    /// (`Node<Element, 1>`), the type with its qualifiers becomes the text, and `$0`, `$1` … are those arguments.
    /// Anything else is refused and left as it is.
    public static func apply(_ sites: [Rule.Rename.Site], to text: Swift.String) -> Rule.Rename.Outcome {
        let tree = Parser.parse(source: text)
        let converter = SourceLocationConverter(fileName: "", tree: tree)
        var edits: [Rule.Rename.Edit] = []
        var applied: [Rule.Rename.Site] = []
        var refused: [Rule.Rename.Refusal] = []
        for site in sites {
            switch Self.edits(for: site, in: tree, converter: converter) {
            case .success(let found):
                edits.append(contentsOf: found)
                applied.append(site)
            case .failure(let refusal):
                refused.append(refusal)
            }
        }
        return .init(text: Rule.Rename.Edit.applied(edits, to: text), applied: applied, refused: refused)
    }

    /// A name as `renamed:` spells it: a base, which may be a dotted path, and the labels when it has
    /// parentheses (`pop(from:)` has the base `pop` and the label `from`; `vacancy()` has none).
    struct Name: Sendable, Hashable {
        let base: Swift.String
        let labels: [Swift.String]?

        init(_ spelled: Swift.String) {
            guard let open = spelled.firstIndex(of: "("), spelled.hasSuffix(")") else {
                self.base = spelled
                self.labels = nil
                return
            }
            self.base = Swift.String(spelled[..<open])
            let inside = spelled[spelled.index(after: open)..<spelled.index(before: spelled.endIndex)]
            self.labels = inside.split(separator: ":", omittingEmptySubsequences: true).map(Swift.String.init)
        }

        /// The last segment of the base, without backticks: the token a use of the name is written with.
        var last: Swift.String {
            let segment = base.split(separator: ".").last.map(Swift.String.init) ?? base
            return segment.replacing("`", with: "")
        }
    }

    private static func edits(
        for site: Rule.Rename.Site,
        in tree: SourceFileSyntax,
        converter: SourceLocationConverter
    ) -> Swift.Result<[Rule.Rename.Edit], Rule.Rename.Refusal> {
        let old = Name(site.old)
        let new = Name(site.new)
        let position = converter.position(ofLine: site.line, column: site.column)
        guard let token = tree.token(at: position), token.positionAfterSkippingLeadingTrivia == position else {
            return .failure(.init(site: site, reason: "no token begins at \(site.line):\(site.column)"))
        }
        let written = token.text.replacing("`", with: "")
        if site.rewrite, old.last == "init" {
            return Self.rewrite(initializerAt: token, site: site)
        }
        if site.rewrite {
            guard written == old.last else {
                return .failure(.init(site: site, reason: "the token there is `\(token.text)`, not `\(old.last)`"))
            }
            return Self.rewrite(at: token, site: site)
        }
        var edits: [Rule.Rename.Edit] = []
        let initializer = old.last == "init" && new.last == "init"
        // `Module::Old`: the compiler points at the module. The new name is written over both.
        if !initializer, written != old.last,
            let selector = token.nextToken(viewMode: .sourceAccurate), selector.tokenKind == .colonColon,
            let name = selector.nextToken(viewMode: .sourceAccurate), name.text.replacing("`", with: "") == old.last,
            new.labels == nil || new.labels == old.labels
        {
            return .success([
                .init(
                    start: token.positionAfterSkippingLeadingTrivia.utf8Offset,
                    end: name.endPositionBeforeTrailingTrivia.utf8Offset,
                    text: new.base
                )
            ])
        }
        if !initializer {
            guard written == old.last else {
                return .failure(.init(site: site, reason: "the token there is `\(token.text)`, not `\(old.last)`"))
            }
            if let path = Self.path(at: token, renamedTo: new) {
                edits.append(path)
            } else if written != new.base {
                edits.append(
                    .init(
                        start: token.positionAfterSkippingLeadingTrivia.utf8Offset,
                        end: token.endPositionBeforeTrailingTrivia.utf8Offset,
                        text: new.base
                    )
                )
            }
        }
        guard let labels = new.labels, labels != old.labels else { return .success(edits) }
        switch Self.relabel(at: token, to: labels, site: site) {
        case .success(let found):
            return .success(edits + found)
        case .failure(let refusal):
            return .failure(refusal)
        }
    }

    /// The edit that writes a rewrite's text over the use at `token`: the name alone where no call is written
    /// (a property), else the name and its call.
    private static func rewrite(
        at token: TokenSyntax,
        site: Rule.Rename.Site
    ) -> Swift.Result<[Rule.Rename.Edit], Rule.Rename.Refusal> {
        let start = token.positionAfterSkippingLeadingTrivia.utf8Offset
        if let (node, generics) = Self.specialization(at: token) {
            var text = site.new
            for index in (0..<10).reversed() where text.contains("$\(index)") {
                guard index < generics.count else {
                    return .failure(
                        .init(site: site, reason: "the rewrite names $\(index) and the type writes \(generics.count) generic arguments")
                    )
                }
                text = text.replacing("$\(index)", with: generics[index])
            }
            return .success([
                .init(
                    start: node.positionAfterSkippingLeadingTrivia.utf8Offset,
                    end: node.endPositionBeforeTrailingTrivia.utf8Offset,
                    text: text
                )
            ])
        }
        guard let call = Self.call(around: token) else {
            guard !site.new.contains("$") else {
                return .failure(.init(site: site, reason: "the rewrite takes arguments and no call is written there"))
            }
            return .success([.init(start: start, end: token.endPositionBeforeTrailingTrivia.utf8Offset, text: site.new)])
        }
        var arguments = call.arguments.map { $0.expression.trimmedDescription }
        if let closure = call.trailingClosure { arguments.append(closure.trimmedDescription) }
        arguments.append(contentsOf: call.additionalTrailingClosures.map { $0.closure.trimmedDescription })
        var text = site.new
        for index in (0..<10).reversed() where text.contains("$\(index)") {
            guard index < arguments.count else {
                return .failure(.init(site: site, reason: "the rewrite names $\(index) and the call writes \(arguments.count) arguments"))
            }
            text = text.replacing("$\(index)", with: arguments[index])
        }
        return .success([.init(start: start, end: call.endPositionBeforeTrailingTrivia.utf8Offset, text: text)])
    }

    /// The edit that writes a rewrite's text over an initializer's call at `token`, which is the type's name
    /// (`Tagged(x)`, `Tagged<A, B>(x)`) or `init` (`Tagged.init(x)`). The type as it is written stays; the text
    /// from its first `.` on (`Tagged.quantized($0)` and `.quantized($0)` say the same) replaces the rest.
    private static func rewrite(
        initializerAt token: TokenSyntax,
        site: Rule.Rename.Site
    ) -> Swift.Result<[Rule.Rename.Edit], Rule.Rename.Refusal> {
        guard let call = Self.call(around: token) else {
            return .failure(.init(site: site, reason: "the rewrite is of an initializer and no call is written there"))
        }
        guard let dot = site.new.firstIndex(of: "."), !site.new[..<dot].contains("$") else {
            return .failure(.init(site: site, reason: "the rewrite of an initializer names no member"))
        }
        var text = Swift.String(site.new[dot...])
        var arguments = call.arguments.map { $0.expression.trimmedDescription }
        if let closure = call.trailingClosure { arguments.append(closure.trimmedDescription) }
        arguments.append(contentsOf: call.additionalTrailingClosures.map { $0.closure.trimmedDescription })
        for index in (0..<10).reversed() where text.contains("$\(index)") {
            guard index < arguments.count else {
                return .failure(.init(site: site, reason: "the rewrite names $\(index) and the call writes \(arguments.count) arguments"))
            }
            text = text.replacing("$\(index)", with: arguments[index])
        }
        let start: Swift.Int
        if token.text == "init", let member = call.calledExpression.as(MemberAccessExprSyntax.self) {
            start = member.period.positionAfterSkippingLeadingTrivia.utf8Offset
        } else {
            start = call.calledExpression.endPositionBeforeTrailingTrivia.utf8Offset
        }
        return .success([.init(start: start, end: call.endPositionBeforeTrailingTrivia.utf8Offset, text: text)])
    }

    /// The type written with generic arguments whose name is `token` (`Node<Element, 1>`, in a type position or
    /// in an expression), with its qualifiers, and the arguments as they are written: what a rewrite of a type
    /// replaces, `$0`, `$1` … being those arguments.
    private static func specialization(at token: TokenSyntax) -> (Syntax, [Swift.String])? {
        if let type = token.parent?.as(IdentifierTypeSyntax.self), let clause = type.genericArgumentClause {
            return (Syntax(type), clause.arguments.map { $0.argument.trimmedDescription })
        }
        if let type = token.parent?.as(MemberTypeSyntax.self), type.name.id == token.id,
            let clause = type.genericArgumentClause
        {
            return (Syntax(type), clause.arguments.map { $0.argument.trimmedDescription })
        }
        guard let reference = token.parent?.as(DeclReferenceExprSyntax.self) else { return nil }
        var node = Syntax(reference)
        if let member = node.parent?.as(MemberAccessExprSyntax.self), member.declName.id == reference.id {
            node = Syntax(member)
        }
        guard let specialized = node.parent?.as(GenericSpecializationExprSyntax.self) else { return nil }
        return (Syntax(specialized), specialized.genericArgumentClause.arguments.map { $0.argument.trimmedDescription })
    }

    /// The edit that writes a type's new path in place of the whole qualified name that ends at `token`
    /// (`Type.Record.Field` becomes `Algebra.Shape.Field`), when the new name is a path to a type: the old
    /// qualifiers name where the type was, not where it is.
    private static func path(at token: TokenSyntax, renamedTo new: Name) -> Rule.Rename.Edit? {
        guard new.base.contains("."), new.labels == nil, new.last.first?.isUppercase == true else { return nil }
        let qualified: Syntax?
        if let member = token.parent?.as(MemberTypeSyntax.self), member.name.id == token.id {
            qualified = Syntax(member)
        } else if let reference = token.parent?.as(DeclReferenceExprSyntax.self),
            let member = reference.parent?.as(MemberAccessExprSyntax.self), member.declName.id == reference.id,
            member.base != nil
        {
            qualified = Syntax(member)
        } else {
            qualified = nil
        }
        let node = qualified ?? Syntax(token)
        return .init(
            start: node.positionAfterSkippingLeadingTrivia.utf8Offset,
            end: node.endPositionBeforeTrailingTrivia.utf8Offset,
            text: new.base
        )
    }

    /// The edits that give the reference or call written at `token` the labels `labels`.
    private static func relabel(
        at token: TokenSyntax,
        to labels: [Swift.String],
        site: Rule.Rename.Site
    ) -> Swift.Result<[Rule.Rename.Edit], Rule.Rename.Refusal> {
        if let reference = token.parent?.as(DeclReferenceExprSyntax.self), let names = reference.argumentNames {
            let spelled = "(" + labels.map { "\($0):" }.joined() + ")"
            return .success([
                .init(
                    start: names.positionAfterSkippingLeadingTrivia.utf8Offset,
                    end: names.endPositionBeforeTrailingTrivia.utf8Offset,
                    text: spelled
                )
            ])
        }
        guard let call = Self.call(around: token) else {
            return .failure(.init(site: site, reason: "the new name has labels and no call is written there"))
        }
        let closures = (call.trailingClosure == nil ? 0 : 1) + call.additionalTrailingClosures.count
        let arguments = Swift.Array(call.arguments)
        guard arguments.count + closures == labels.count else {
            return .failure(
                .init(
                    site: site,
                    reason: "the call writes \(arguments.count + closures) arguments and the new name has \(labels.count) labels"
                )
            )
        }
        var edits: [Rule.Rename.Edit] = []
        for (argument, label) in zip(arguments, labels) {
            let current = argument.label?.text ?? "_"
            guard current != label else { continue }
            let expression = argument.expression.positionAfterSkippingLeadingTrivia.utf8Offset
            if label == "_" {
                edits.append(.init(start: argument.positionAfterSkippingLeadingTrivia.utf8Offset, end: expression, text: ""))
            } else if let written = argument.label {
                edits.append(
                    .init(
                        start: written.positionAfterSkippingLeadingTrivia.utf8Offset,
                        end: written.endPositionBeforeTrailingTrivia.utf8Offset,
                        text: label
                    )
                )
            } else {
                edits.append(.init(start: expression, end: expression, text: "\(label): "))
            }
        }
        return .success(edits)
    }

    /// The call whose called expression holds `token`: walked up through the reference, member accesses and
    /// generic arguments only, so that the token's own call is found and not one that encloses it.
    private static func call(around token: TokenSyntax) -> FunctionCallExprSyntax? {
        var node = Syntax(token)
        while let parent = node.parent {
            if let call = parent.as(FunctionCallExprSyntax.self) {
                return call.calledExpression.id == node.id ? call : nil
            }
            guard parent.is(DeclReferenceExprSyntax.self) || parent.is(MemberAccessExprSyntax.self)
                || parent.is(GenericSpecializationExprSyntax.self) || parent.is(GenericArgumentClauseSyntax.self)
                || parent.is(IdentifierTypeSyntax.self) || parent.is(MemberTypeSyntax.self)
                || parent.is(TypeExprSyntax.self)
            else { return nil }
            node = parent
        }
        return nil
    }
}
