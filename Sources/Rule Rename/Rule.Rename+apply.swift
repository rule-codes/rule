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
        if token.tokenKind == .leftParen, old.last == "callAsFunction" {
            return Self.callable(at: token, site: site, new: new)
        }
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

    /// The edits at a use of a deprecated `callAsFunction` written as a call of the value (`serialize(pretty: true)`),
    /// where the compiler points at `(`. A rewrite's text that starts with `callAsFunction` stays a call of the value;
    /// one that names another member (`bytes($0)`) is written as that member's call. A rename to another name
    /// (`apply(_:)`) writes `.apply` in front of the call; the labels follow as at any call.
    private static func callable(
        at token: TokenSyntax,
        site: Rule.Rename.Site,
        new: Name
    ) -> Swift.Result<[Rule.Rename.Edit], Rule.Rename.Refusal> {
        guard let call = token.parent?.as(FunctionCallExprSyntax.self), call.leftParen?.id == token.id else {
            return .failure(.init(site: site, reason: "the `(` at \(site.line):\(site.column) opens no call"))
        }
        let start = token.positionAfterSkippingLeadingTrivia.utf8Offset
        if site.rewrite {
            switch Self.filled(site.new, call: call, old: Name(site.old), site: site) {
            case .success(let text):
                let spelled = text.hasPrefix("callAsFunction") ? Swift.String(text.dropFirst("callAsFunction".count)) : "." + text
                return .success([.init(start: start, end: call.endPositionBeforeTrailingTrivia.utf8Offset, text: spelled)])

            case .failure(let refusal):
                return .failure(refusal)
            }
        }
        var edits: [Rule.Rename.Edit] = []
        if new.last != "callAsFunction" {
            guard !new.base.contains(".") else {
                return .failure(.init(site: site, reason: "a call of the value cannot be renamed to the path \(new.base)"))
            }
            edits.append(.init(start: start, end: start, text: "." + new.base))
        }
        guard let labels = new.labels, labels != Name(site.old).labels else { return .success(edits) }
        switch Self.relabel(call, to: labels, site: site) {
        case .success(let found): return .success(edits + found)
        case .failure(let refusal): return .failure(refusal)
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
            let text: Swift.String
            switch Self.substituted(site.new, generics) {
            case .success(let done): text = done

            case .failure(let missing):
                return .failure(
                    .init(site: site, reason: "the rewrite names $\(missing.index) and the type writes \(generics.count) generic arguments")
                )
            }
            return .success([
                .init(
                    start: node.positionAfterSkippingLeadingTrivia.utf8Offset,
                    end: node.endPositionBeforeTrailingTrivia.utf8Offset,
                    text: text
                )
            ])
        }
        // The compiler leaves out the labels of a name that is not overloaded (`'removeFront' is deprecated`). A use
        // whose old name has no labels and whose rewrite is not itself a call and takes no arguments is a type or a
        // property: the call after it, if any, belongs to the value, not to the name.
        let named = Name(site.old).labels != nil || site.new.contains("$") || site.new.hasSuffix(")")
        guard named, let call = Self.call(around: token) else {
            guard !site.new.contains("$") else {
                return .failure(.init(site: site, reason: "the rewrite takes arguments and no call is written there"))
            }
            let qualified = Self.qualified(at: token, rewrittenTo: site.new)
            let from = qualified?.positionAfterSkippingLeadingTrivia.utf8Offset ?? start
            return .success([.init(start: from, end: token.endPositionBeforeTrailingTrivia.utf8Offset, text: site.new)])
        }
        let text: Swift.String
        switch Self.filled(site.new, call: call, old: Name(site.old), site: site) {
        case .success(let done): text = done
        case .failure(let refusal): return .failure(refusal)
        }
        return .success([.init(start: start, end: call.endPositionBeforeTrailingTrivia.utf8Offset, text: text)])
    }

    /// The qualifiers in front of `token` that a rewrite to a type's path replaces: `Terminal.Mode.Screen.enable`
    /// with the rewrite ``ECMA.`48`.Screen.alternateBufferEnter`` is written over from `Terminal` on, because the old
    /// qualifiers name where the property was. Only a chain of type names (each starting with a capital) counts, so
    /// a use on a value (`screen.enable`) keeps its receiver.
    private static func qualified(at token: TokenSyntax, rewrittenTo text: Swift.String) -> Syntax? {
        guard text.contains("."), let first = text.first, first.isUppercase || first == "`" else { return nil }
        guard let reference = token.parent?.as(DeclReferenceExprSyntax.self),
            let member = reference.parent?.as(MemberAccessExprSyntax.self), member.declName.id == reference.id,
            let base = member.base
        else { return nil }
        var node: ExprSyntax? = base
        while let current = node {
            if let name = current.as(DeclReferenceExprSyntax.self) {
                guard let letter = name.baseName.text.replacing("`", with: "").first, letter.isUppercase || letter.isNumber
                else { return nil }
                return Syntax(member)
            }
            guard let access = current.as(MemberAccessExprSyntax.self),
                let letter = access.declName.baseName.text.replacing("`", with: "").first,
                letter.isUppercase || letter.isNumber
            else { return nil }
            node = access.base
        }
        return nil
    }

    /// A rewrite's text with `$0`, `$1` … replaced, in one pass, by the arguments the call writes. When the call
    /// leaves out defaulted arguments, the written ones are matched to the old name's labels in order, and an
    /// argument of the text that is only a left-out `$n` (`palette: $5`) is dropped, so the new declaration's default
    /// applies. A left-out `$n` inside a larger expression is refused.
    private static func filled(
        _ template: Swift.String,
        call: FunctionCallExprSyntax,
        old: Name,
        site: Rule.Rename.Site
    ) -> Swift.Result<Swift.String, Rule.Rename.Refusal> {
        let written = call.arguments.map { (label: $0.label?.text ?? "_", text: $0.expression.trimmedDescription) }
        var closures: [Swift.String] = []
        if let closure = call.trailingClosure { closures.append(closure.trimmedDescription) }
        closures.append(contentsOf: call.additionalTrailingClosures.map { $0.closure.trimmedDescription })
        let count = written.count + closures.count
        var arguments: [Swift.String?] = written.map(\.text) + closures
        var text = template
        if let labels = old.labels, labels.count > count {
            guard closures.isEmpty else {
                return .failure(
                    .init(site: site, reason: "the call leaves out defaulted arguments and has a trailing closure")
                )
            }
            guard let positions = Self.positions(of: written.map(\.label), in: labels) else {
                return .failure(.init(site: site, reason: "the call's labels do not match \(site.old)"))
            }
            arguments = labels.map { _ in nil }
            for (argument, position) in zip(written, positions) { arguments[position] = argument.text }
            let missing = Swift.Set(arguments.indices.filter { arguments[$0] == nil })
            text = Self.dropping(missing, from: template)
        }
        switch Self.substituted(text, arguments) {
        case .success(let done): return .success(done)

        case .failure(let missing):
            return .failure(.init(site: site, reason: "the rewrite names $\(missing.index) and the call writes \(count) arguments"))
        }
    }

    /// The `$n` of a rewrite that the use writes no argument for.
    struct Missing: Swift.Error {
        let index: Swift.Int
    }

    /// The position in `labels` of each written label, matched in order as the compiler matches them.
    static func positions(of written: [Swift.String], in labels: [Swift.String]) -> [Swift.Int]? {
        var positions: [Swift.Int] = []
        var next = 0
        for label in written {
            while next < labels.count, labels[next] != label { next += 1 }
            guard next < labels.count else { return nil }
            positions.append(next)
            next += 1
        }
        return positions
    }

    /// The text with each argument that is only `$n`, for `n` in `indices`, removed from its argument list.
    private static func dropping(_ indices: Swift.Set<Swift.Int>, from template: Swift.String) -> Swift.String {
        guard !indices.isEmpty else { return template }
        // Only the rewrite's own call, the outermost one: `$1` inside `Cardinal($1)` is an expression, not an argument.
        final class Dropper: SyntaxRewriter {
            let names: Swift.Set<Swift.String>
            var done = false
            init(_ names: Swift.Set<Swift.String>) {
                self.names = names
                super.init(viewMode: .sourceAccurate)
            }
            override func visit(_ node: FunctionCallExprSyntax) -> ExprSyntax {
                guard !done else { return ExprSyntax(node) }
                done = true
                var kept = node.arguments.filter { !names.contains($0.expression.trimmedDescription) }
                guard kept.count != node.arguments.count else { return ExprSyntax(node) }
                if let last = kept.indices.last { kept[last] = kept[last].with(\.trailingComma, nil) }
                if let first = kept.first, let original = node.arguments.first, first.id != original.id {
                    kept[kept.startIndex] = first.with(\.leadingTrivia, original.leadingTrivia)
                }
                return ExprSyntax(node.with(\.arguments, LabeledExprListSyntax(kept)))
            }
        }
        let tree = Parser.parse(source: template)
        return Dropper(Swift.Set(indices.map { "$\($0)" })).rewrite(Syntax(tree)).description
    }

    /// `template` with each `$n` replaced by `arguments[n]`, in one pass, so that a `$0` inside an argument (a
    /// closure's own parameter) stays as it is. The failure is the first `n` that has no argument.
    static func substituted(_ template: Swift.String, _ arguments: [Swift.String?]) -> Swift.Result<Swift.String, Missing> {
        var result = ""
        var rest = Swift.Substring(template)
        while let dollar = rest.firstIndex(of: "$") {
            result += rest[..<dollar]
            let digits = rest[rest.index(after: dollar)...].prefix { $0.isASCII && $0.isNumber }
            guard let index = Swift.Int(digits) else {
                result.append("$")
                rest = rest[rest.index(after: dollar)...]
                continue
            }
            guard index < arguments.count, let argument = arguments[index] else { return .failure(.init(index: index)) }
            result += argument
            rest = rest[digits.endIndex...]
        }
        result += rest
        return .success(result)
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
        let text: Swift.String
        switch Self.filled(Swift.String(site.new[dot...]), call: call, old: Name(site.old), site: site) {
        case .success(let done): text = done
        case .failure(let refusal): return .failure(refusal)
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
        return Self.relabel(call, to: labels, site: site)
    }

    /// The edits that give `call` the labels `labels`. A call that leaves out defaulted arguments is matched to the
    /// old name's labels in order, and each written argument takes the new label at its place. A new name that
    /// moves a label to another place is refused: relabelling by place would swap the values.
    private static func relabel(
        _ call: FunctionCallExprSyntax,
        to labels: [Swift.String],
        site: Rule.Rename.Site
    ) -> Swift.Result<[Rule.Rename.Edit], Rule.Rename.Refusal> {
        let closures = (call.trailingClosure == nil ? 0 : 1) + call.additionalTrailingClosures.count
        let arguments = Swift.Array(call.arguments)
        let old = Name(site.old).labels
        if let old, old.count == labels.count {
            for (place, label) in labels.enumerated() where label != "_" && old[place] != label {
                guard let elsewhere = old.firstIndex(of: label), elsewhere != place else { continue }
                return .failure(
                    .init(site: site, reason: "the new name moves the label `\(label):` to another place")
                )
            }
        }
        var targets: [Swift.String]
        if arguments.count + closures == labels.count {
            targets = Swift.Array(labels.prefix(arguments.count))
        } else if closures == 0, let old, old.count == labels.count, arguments.count < labels.count,
            let positions = Self.positions(of: arguments.map { $0.label?.text ?? "_" }, in: old)
        {
            targets = positions.map { labels[$0] }
        } else {
            return .failure(
                .init(
                    site: site,
                    reason: "the call writes \(arguments.count + closures) arguments and the new name has \(labels.count) labels"
                )
            )
        }
        var edits: [Rule.Rename.Edit] = []
        for (argument, label) in zip(arguments, targets) {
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
            // A member access is climbed only from its name: from its base, the call is the next member's.
            if let member = parent.as(MemberAccessExprSyntax.self), member.declName.id != node.id { return nil }
            if let member = parent.as(MemberTypeSyntax.self), member.name.id != node.id { return nil }
            guard
                parent.is(DeclReferenceExprSyntax.self) || parent.is(MemberAccessExprSyntax.self)
                    || parent.is(GenericSpecializationExprSyntax.self) || parent.is(GenericArgumentClauseSyntax.self)
                    || parent.is(IdentifierTypeSyntax.self) || parent.is(MemberTypeSyntax.self)
                    || parent.is(TypeExprSyntax.self)
            else { return nil }
            node = parent
        }
        return nil
    }
}
