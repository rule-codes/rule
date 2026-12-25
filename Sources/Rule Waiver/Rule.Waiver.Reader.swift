#if Command
    internal import Path
    internal import Rule
    internal import Rule_Reason
    internal import SwiftParser
    internal import SwiftSyntax

    extension Rule.Waiver {
        final class Reader: SyntaxVisitor {
            let file: Path::Path
            let lines: [Swift.Substring]
            let locations: SourceLocationConverter
            let declarations: Declarations
            var templates = false
            var places: [Rule.Waiver] = []

            init(file: Path::Path, text: Swift.String, tree: SourceFileSyntax, declarations: Declarations) {
                self.file = file
                self.lines = text.split(separator: "\n", omittingEmptySubsequences: false)
                self.locations = SourceLocationConverter(fileName: file.description, tree: tree)
                self.declarations = declarations
                super.init(viewMode: .sourceAccurate)
                self.templates = tree.statements.contains {
                    $0.item.as(ImportDeclSyntax.self)?.path.trimmedDescription == "SwiftSyntaxMacros"
                }
            }

            override func visit(_ node: IfConfigClauseSyntax) -> SyntaxVisitorContinueKind {
                node.condition?.trimmedDescription == "false" ? .skipChildren : .visitChildren
            }

            override func visit(_ node: AttributeSyntax) -> SyntaxVisitorContinueKind {
                switch node.attributeName.trimmedDescription {
                case "unchecked":
                    let base = node.parent?.parent?.as(AttributedTypeSyntax.self)?.baseType.trimmedDescription ?? ""
                    if !base.hasSuffix("BitwiseCopyable") { conformance(.unchecked, at: Syntax(node)) }

                case "preconcurrency", "_predatesConcurrency":
                    if node.parent?.parent?.is(AttributedTypeSyntax.self) == true {
                        conformance(.preconcurrency, at: Syntax(node))
                    } else if let declaration = node.parent?.parent {
                        add(.preconcurrency, at: Syntax(node), subject: Rule.Waiver.name(of: declaration), bound: [declaration.trimmedDescription])
                    }

                case "unsafeSendable", "_unsafeSendable", "unsafeMainActor", "_unsafeMainActor", "_unsafeInheritExecutor":
                    member(.attribute, at: Syntax(node))

                default:
                    break
                }
                return .visitChildren
            }

            override func visit(_ node: IdentifierTypeSyntax) -> SyntaxVisitorContinueKind {
                if node.name.text == "UnsafeSendable", node.parent?.is(InheritedTypeSyntax.self) == true {
                    conformance(.unchecked, at: Syntax(node))
                }
                return .visitChildren
            }

            override func visit(_ node: DeclModifierSyntax) -> SyntaxVisitorContinueKind {
                guard node.name.text == "nonisolated", node.detail?.detail.text == "unsafe" else { return .visitChildren }
                if let variable = node.parent?.parent, enclosing(variable) == nil {
                    let type = Rule.Waiver.path(of: variable)
                    if type.isEmpty {
                        add(.unsafe, at: Syntax(node), subject: Rule.Waiver.name(of: variable), bound: [variable.trimmedDescription])
                    } else {
                        add(.unsafe, at: Syntax(node), subject: type, bound: declarations.types[type] ?? [])
                    }
                } else {
                    member(.unsafe, at: Syntax(node))
                }
                return .visitChildren
            }

            override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
                let name = node.baseName.text.drop { $0 == "_" }
                if name == "assumeIsolated" || name == "unsafeAssumeIsolated" {
                    member(.assumption, at: Syntax(node))
                }
                return .visitChildren
            }

            override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
                let callee =
                    node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text
                    ?? node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
                if callee == "unsafeBitCast", let to = node.arguments.first(where: { $0.label?.text == "to" }) {
                    var written = to.expression.trimmedDescription
                    if written.hasSuffix(".self") { written.removeLast(5) }
                    if let type = Rule.Waiver.type(written), Rule.Waiver.opts(type, functions: declarations.functions) {
                        member(.cast, at: Syntax(node))
                    }
                }
                if Rule.Waiver.manifest(file) { setting(node, callee: callee) }
                return .visitChildren
            }

            override func visit(_ node: StringSegmentSyntax) -> SyntaxVisitorContinueKind {
                let text = node.content.text
                if templates, ["@unchecked", "nonisolated(unsafe)", "@preconcurrency"].contains(where: { text.contains($0) }) {
                    member(.template, at: Syntax(node))
                }
                return .visitChildren
            }

            private func setting(_ node: FunctionCallExprSyntax, callee: Swift.String?) {
                if callee == "swiftLanguageMode" || callee == "swiftLanguageVersion",
                    let mode = node.arguments.first?.expression.trimmedDescription, !Rule.Waiver.complete(mode)
                {
                    member(.mode, at: Syntax(node))
                }
                for argument in node.arguments
                where argument.label?.text == "swiftLanguageModes" || argument.label?.text == "swiftLanguageVersions" {
                    let modes = argument.expression.as(ArrayExprSyntax.self)?.elements.map(\.expression.trimmedDescription) ?? []
                    if !modes.isEmpty, !modes.contains(where: { Rule.Waiver.complete($0) }) {
                        member(.mode, at: Syntax(argument))
                    }
                }
                if callee == "unsafeFlags", let flags = node.arguments.first?.expression.as(ArrayExprSyntax.self) {
                    let written = flags.elements.compactMap {
                        $0.expression.as(StringLiteralExprSyntax.self)?.representedLiteralValue
                    }
                    let off: Swift.Set<Swift.String> = [
                        "-strict-concurrency=minimal", "-strict-concurrency=targeted", "-disable-actor-data-race-checks",
                        "-disable-dynamic-actor-isolation",
                    ]
                    let version = written.firstIndex(of: "-swift-version").map { written.index(after: $0) }
                    if written.contains(where: { off.contains($0) })
                        || version.map({ $0 < written.endIndex && written[$0] < "6" }) == true
                    {
                        member(.flag, at: Syntax(node))
                    }
                }
            }

            private func enclosing(_ node: Syntax) -> Syntax? {
                var found: Syntax?
                var current = node.parent
                while let candidate = current {
                    if candidate.asProtocol((any DeclGroupSyntax).self) != nil { break }
                    if candidate.is(FunctionDeclSyntax.self) || candidate.is(InitializerDeclSyntax.self)
                        || candidate.is(DeinitializerDeclSyntax.self) || candidate.is(SubscriptDeclSyntax.self)
                        || candidate.is(ClosureExprSyntax.self) || candidate.is(AccessorBlockSyntax.self)
                    {
                        found = candidate
                    }
                    current = candidate.parent
                }
                if let block = found, block.is(AccessorBlockSyntax.self) || block.is(ClosureExprSyntax.self) {
                    var holder = block.parent
                    while let candidate = holder, !candidate.is(VariableDeclSyntax.self), !candidate.is(SubscriptDeclSyntax.self) {
                        holder = candidate.parent
                    }
                    return holder ?? block
                }
                return found
            }

            private func member(_ kind: Rule.Waiver.Kind, at node: Syntax) {
                var declaration = enclosing(node)
                var current: Syntax? = node
                while declaration == nil, let candidate = current {
                    if candidate.parent?.is(MemberBlockItemSyntax.self) == true
                        || candidate.parent?.is(CodeBlockItemSyntax.self) == true
                            && candidate.parent?.parent?.parent?.is(SourceFileSyntax.self) == true
                    {
                        declaration = candidate
                    }
                    current = candidate.parent
                }
                let bound = declaration ?? node
                let type = Rule.Waiver.path(of: bound.parent ?? bound)
                let name = Rule.Waiver.name(of: bound)
                add(kind, at: node, subject: type.isEmpty ? name : "\(type) \(name)", bound: [bound.trimmedDescription])
            }

            private func conformance(_ kind: Rule.Waiver.Kind, at node: Syntax) {
                let type = Rule.Waiver.path(of: node)
                add(kind, at: node, subject: type, bound: declarations.types[type] ?? [])
            }

            private func add(_ kind: Rule.Waiver.Kind, at node: Syntax, subject: Swift.String, bound: [Swift.String]) {
                let line = locations.location(for: node.positionAfterSkippingLeadingTrivia).line
                let text = lines.indices.contains(line - 1) ? Rule.Waiver.trimmed(lines[line - 1]) : ""
                places.append(
                    .init(
                        kind: kind,
                        file: file,
                        line: line,
                        subject: subject,
                        text: text,
                        place: Rule.Waiver.place(kind, file: file, subject: subject, text: text, bound: bound)
                    )
                )
            }
        }

        static func place(
            _ kind: Kind,
            file: Path::Path,
            subject: Swift.String,
            text: Swift.String,
            bound: [Swift.String]
        ) -> Rule.Reason.Place {
            .init([file.description, subject, kind.rawValue], code: [kind.rawValue, text] + bound.sorted())
        }

        static func trimmed(_ line: Swift.Substring) -> Swift.String {
            Swift.String(line.drop(while: \.isWhitespace).reversed().drop(while: \.isWhitespace).reversed())
        }

        static func manifest(_ path: Path::Path) -> Swift.Bool {
            let name = path.description.split(separator: "/").last ?? ""
            return name == "Package.swift" || name.hasPrefix("Package@swift-")
        }

        static func complete(_ mode: Swift.String) -> Swift.Bool {
            !["3", "4", "4_2", "5"].contains { mode.hasSuffix(".v\($0)") || mode == "\"\($0)\"" }
        }

        static func type(_ written: Swift.String) -> TypeSyntax? {
            let tree = Parser.parse(source: "typealias Cast = \(written)")
            return tree.statements.first?.item.as(TypeAliasDeclSyntax.self)?.initializer.value
        }

        static func name(of node: Syntax) -> Swift.String {
            if let function = node.as(FunctionDeclSyntax.self) { return "func \(function.name.text)" }
            if node.is(InitializerDeclSyntax.self) { return "init" }
            if node.is(DeinitializerDeclSyntax.self) { return "deinit" }
            if node.is(SubscriptDeclSyntax.self) { return "subscript" }
            if let variable = node.as(VariableDeclSyntax.self) {
                return variable.bindings.first?.pattern.trimmedDescription ?? "var"
            }
            if let imported = node.as(ImportDeclSyntax.self) { return "import \(imported.path.trimmedDescription)" }
            if let extended = node.as(ExtensionDeclSyntax.self) { return plain(extended.extendedType.trimmedDescription) }
            if let named = node.asProtocol((any NamedDeclSyntax).self) { return named.name.text }
            return "top level"
        }
    }
#endif
