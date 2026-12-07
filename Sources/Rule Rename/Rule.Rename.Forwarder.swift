public import Rule_Model
public import SwiftSyntax

extension Rule.Rename {
    /// A declaration that keeps an old name for one landing: marked `@available(*, deprecated, renamed: "<new>")`
    /// or `@available(*, deprecated, message: "rewrite: <text>")`. The lint rule `forwarder` counts exactly these.
    ///
    /// A build of the users warns at each use with the old name and the same `<new>` or `<text>`, so a forwarder
    /// that no build's warning names has no use left and can be deleted.
    public struct Forwarder: Sendable, Hashable {
        /// The name the declaration declares, without labels (`popBack`, `init`, `Cyclic`).
        public let name: Swift.String
        /// The text after `renamed:`, or after `rewrite: ` in the message.
        public let target: Swift.String
        public let rewrite: Swift.Bool
        /// The line of the declaration, from 1.
        public let line: Swift.Int

        public init(name: Swift.String, target: Swift.String, rewrite: Swift.Bool, line: Swift.Int) {
            self.name = name
            self.target = target
            self.rewrite = rewrite
            self.line = line
        }
    }
}

extension Rule.Rename.Forwarder {
    /// What makes a forwarder: its name and its target, as a warning at a use spells them.
    public struct Key: Sendable, Hashable {
        public let name: Swift.String
        public let target: Swift.String
        public let rewrite: Swift.Bool

        public init(name: Swift.String, target: Swift.String, rewrite: Swift.Bool) {
            self.name = name
            self.target = target
            self.rewrite = rewrite
        }

        /// The key of the forwarder a site uses.
        public init(_ site: Rule.Rename.Site) {
            self.init(name: Rule.Rename.Name(site.old).last, target: site.new, rewrite: site.rewrite)
        }
    }

    public var key: Key { .init(name: name, target: target, rewrite: rewrite) }

    /// The target and whether it is a rewrite, when `attribute` marks a forwarder.
    public static func forwarding(_ attribute: AttributeSyntax) -> (target: Swift.String, rewrite: Swift.Bool)? {
        guard attribute.attributeName.trimmedDescription == "available",
            case .availability(let arguments)? = attribute.arguments
        else { return nil }
        var deprecated = false
        var found: (target: Swift.String, rewrite: Swift.Bool)?
        for argument in arguments {
            switch argument.argument {
            case .token(let token):
                if token.text == "deprecated" { deprecated = true }

            case .availabilityLabeledArgument(let labeled):
                let value = Self.literal(labeled.value.trimmedDescription)
                if labeled.label.text == "renamed" { found = (value, false) }
                if labeled.label.text == "message", value.hasPrefix("rewrite: ") {
                    found = (Swift.String(value.dropFirst("rewrite: ".count)), true)
                }

            default:
                break
            }
        }
        guard deprecated else { return nil }
        return found
    }

    /// The contents of a string literal as it is written, without its quotes.
    private static func literal(_ written: Swift.String) -> Swift.String {
        guard written.count >= 2, written.hasPrefix("\""), written.hasSuffix("\"") else { return written }
        return Swift.String(written.dropFirst().dropLast())
    }

    /// The name a declaration declares, without labels.
    static func name(of declaration: DeclSyntax) -> Swift.String? {
        if let d = declaration.as(FunctionDeclSyntax.self) { return d.name.text.replacing("`", with: "") }
        if declaration.is(InitializerDeclSyntax.self) { return "init" }
        if declaration.is(SubscriptDeclSyntax.self) { return "subscript" }
        if let d = declaration.as(VariableDeclSyntax.self), d.bindings.count == 1,
            let pattern = d.bindings.first?.pattern.as(IdentifierPatternSyntax.self)
        {
            return pattern.identifier.text.replacing("`", with: "")
        }
        if let d = declaration.as(TypeAliasDeclSyntax.self) { return d.name.text.replacing("`", with: "") }
        if let d = declaration.as(StructDeclSyntax.self) { return d.name.text.replacing("`", with: "") }
        if let d = declaration.as(ClassDeclSyntax.self) { return d.name.text.replacing("`", with: "") }
        if let d = declaration.as(EnumDeclSyntax.self) { return d.name.text.replacing("`", with: "") }
        if let d = declaration.as(ActorDeclSyntax.self) { return d.name.text.replacing("`", with: "") }
        if let d = declaration.as(ProtocolDeclSyntax.self) { return d.name.text.replacing("`", with: "") }
        if let d = declaration.as(EnumCaseDeclSyntax.self), d.elements.count == 1 {
            return d.elements.first?.name.text.replacing("`", with: "")
        }
        return nil
    }

    /// The forwarder `declaration` is, when its attributes mark one.
    static func forwarder(_ declaration: DeclSyntax, converter: SourceLocationConverter) -> Self? {
        guard let attributes = declaration.asProtocol((any WithAttributesSyntax).self)?.attributes,
            let name = Self.name(of: declaration)
        else { return nil }
        for element in attributes {
            guard let attribute = element.as(AttributeSyntax.self), let found = Self.forwarding(attribute) else { continue }
            let line = converter.location(for: declaration.positionAfterSkippingLeadingTrivia).line
            return .init(name: name, target: found.target, rewrite: found.rewrite, line: line)
        }
        return nil
    }
}
