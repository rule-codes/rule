#if Command
    internal import File_System
    package import Git
    package import Rule
    internal import SwiftParser
    internal import SwiftSyntax

    extension Rule.Source.Surface {
        package struct Page {
            let target: Swift.String?
            let walker: Walker
            let tree: Syntax
            let locks: Locks
            let converter: SourceLocationConverter

            package init(path: Git.Path, text: Swift.String) {
                let tree = Parser.parse(source: text)
                var walker = Walker()
                walker.walk(tree.statements, in: .file)
                self.target = Rule.Source.Surface.target(of: path)
                self.walker = walker
                self.tree = Syntax(tree)
                self.locks = Locks(of: Syntax(tree))
                self.converter = SourceLocationConverter(fileName: path.description, tree: tree)
            }
        }
    }

    extension Rule.Source.Surface.Page {
        static let importing: Swift.Set<Swift.String> = ["foundation import", "platform framework import"]
        static let filing: Swift.Set<Swift.String> = [
            "bare file name", "extension file naming", "file name nested path", "test file suffix",
        ]
        static let witnessing: Swift.Set<Swift.String> = ["existential parameter"]
        static let naming: Swift.Set<Swift.String> = ["raw concept"]
        static let locking: Swift.Set<Swift.String> = ["legacy lock", "nonstandard lock"]
        static let yielding: Swift.Set<Swift.String> = ["task sleep"]
        static let conforming: Swift.Set<Swift.String> = ["AvoidRetroactiveConformances"]
        static let overriding: Swift.Set<Swift.String> = ["unneeded_override"]
        static let spelling: Swift.Set<Swift.String> = [
            "NoVoidReturnOnFunctionSignature", "ReturnVoidInsteadOfEmptyTuple", "redundant_void_return", "syntactic_sugar", "void_return",
        ]

        package func passes(
            rule: Swift.String,
            line: Swift.Int,
            column: Swift.Int,
            in upstream: Rule.Repository.Standing.Upstream
        ) -> Swift.Bool {
            if Self.filing.contains(rule) { return upstream.files.contains(converter.location(for: tree.position).file) }
            guard line > 0, column > 0 else { return false }
            if rule == "empty target" { return target.map(upstream.targets.contains) ?? false }
            let position = converter.position(ofLine: line, column: column)
            if Self.locking.contains(rule), let owner = locks.site(at: position) {
                return owner.map(upstream.locks.contains) ?? false
            }
            if rule == "nonstandard lock" { return boxes(at: position, in: upstream) || stores(at: position, in: upstream) }
            if Self.overriding.contains(rule) { return overrides(at: position, in: upstream) }
            if Self.conforming.contains(rule) { return conforms(at: position, in: upstream) }
            guard Self.importing.contains(rule) else {
                if walker.declarations.contains(where: { $0.passes(at: position, in: upstream) }) { return true }
                if Self.yielding.contains(rule) { return yields(at: position, in: upstream) }
                if Self.naming.contains(rule) {
                    return names(at: position, among: walker.declarations, in: upstream) || unexposed(at: position, in: upstream)
                }
                return Self.witnessing.contains(rule) && (declares(at: position, in: upstream) || witnesses(at: position, in: upstream))
            }
            let imported = walker.imports.first { Rule.Source.Surface.Declaration.holds($0.node, position) }
            guard let imported, let target else { return false }
            return upstream.imports[target]?.contains(imported.module) ?? false
        }
    }

    extension Rule.Source.Surface.Page {
        package func namesakes(line: Swift.Int, column: Swift.Int) -> Swift.Bool {
            guard line > 0, column > 0, let token = tree.token(at: converter.position(ofLine: line, column: column)) else { return false }
            let ancestors = sequence(first: Syntax(token), next: \.parent)
            guard let module = ancestors.lazy.compactMap({ $0.as(IdentifierTypeSyntax.self) }).first?.moduleSelector else { return false }
            return module.moduleName.text != "Swift"
        }

        private func yields(at position: AbsolutePosition, in upstream: Rule.Repository.Standing.Upstream) -> Swift.Bool {
            guard let token = tree.token(at: position) else { return false }
            let ancestors = sequence(first: Syntax(token), next: \.parent)
            guard let call = ancestors.lazy.compactMap({ $0.as(FunctionCallExprSyntax.self) }).first,
                call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "yield",
                let function = ancestors.lazy.compactMap({ $0.as(FunctionDeclSyntax.self) }).first,
                function.name.text.lowercased().contains("yield")
            else { return false }
            let signature = Syntax(function.signature)
            return walker.declarations.contains { $0.parts.contains(signature) && upstream.declarations.contains($0.key) }
        }

        private func overrides(at position: AbsolutePosition, in upstream: Rule.Repository.Standing.Upstream) -> Swift.Bool {
            guard let token = tree.token(at: position),
                let function = sequence(first: Syntax(token), next: \.parent).lazy.compactMap({ $0.as(FunctionDeclSyntax.self) }).first
            else { return false }
            let signature = Syntax(function.signature)
            return walker.declarations.contains { $0.parts.contains(signature) && upstream.declarations.contains($0.key) }
        }

        private func conforms(at position: AbsolutePosition, in upstream: Rule.Repository.Standing.Upstream) -> Swift.Bool {
            guard let token = tree.token(at: position),
                let inherited = sequence(first: Syntax(token), next: \.parent).lazy.compactMap({ $0.as(InheritedTypeSyntax.self) }).first,
                let conformed = Rule.Source.Surface.Conformances.path(of: inherited.type),
                let owner = Rule.Source.Surface.Conformances.owner(of: Syntax(inherited))
            else { return false }
            return upstream.inherits[owner]?.contains(conformed) ?? false
        }

        private func unexposed(at position: AbsolutePosition, in upstream: Rule.Repository.Standing.Upstream) -> Swift.Bool {
            var widened = upstream
            widened.declarations = upstream.unexposed
            let hidden = self.hidden()
            return hidden.contains { $0.passes(at: position, in: widened) } || names(at: position, among: hidden, in: widened)
        }

        private func hidden() -> [Rule.Source.Surface.Declaration] {
            var whole = Rule.Source.Surface.Walker(every: true)
            if let file = tree.as(SourceFileSyntax.self) { whole.walk(file.statements, in: .file) }
            let visible = Swift.Set(walker.declarations.map(\.key))
            return whole.declarations.filter { !visible.contains($0.key) }
        }

        private func boxes(at position: AbsolutePosition, in upstream: Rule.Repository.Standing.Upstream) -> Swift.Bool {
            guard let token = tree.token(at: position),
                let type = sequence(first: Syntax(token), next: \.parent).lazy.compactMap({ $0.as(ClassDeclSyntax.self) }).first,
                Rule.Source.Surface.Declaration.holds(Syntax(type.name), position),
                let generics = type.genericParameterClause.map(Syntax.init)
            else { return false }
            return walker.declarations.contains { $0.parts.contains(generics) && upstream.declarations.contains($0.key) }
                || hidden().contains { $0.parts.contains(generics) && upstream.unexposed.contains($0.key) }
        }

        private func stores(at position: AbsolutePosition, in upstream: Rule.Repository.Standing.Upstream) -> Swift.Bool {
            guard let token = tree.token(at: position),
                let variable = sequence(first: Syntax(token), next: \.parent).lazy.compactMap({ $0.as(VariableDeclSyntax.self) }).first,
                variable.positionAfterSkippingLeadingTrivia == position,
                let owner = Rule.Source.Surface.Conformances.owner(of: Syntax(variable))
            else { return false }
            return upstream.stored.contains(Rule.Source.Surface.Locks.text(of: variable, in: owner))
        }

        private func names(
            at position: AbsolutePosition,
            among declarations: [Rule.Source.Surface.Declaration],
            in upstream: Rule.Repository.Standing.Upstream
        ) -> Swift.Bool {
            guard let token = tree.token(at: position),
                let binding = sequence(first: Syntax(token), next: \.parent).lazy.compactMap({ $0.as(PatternBindingSyntax.self) }).first,
                Rule.Source.Surface.Declaration.holds(Syntax(binding.pattern), position),
                let type = binding.typeAnnotation.map(Syntax.init)
            else { return false }
            return declarations.contains { $0.parts.contains(type) && upstream.declarations.contains($0.key) }
        }

        private func declares(at position: AbsolutePosition, in upstream: Rule.Repository.Standing.Upstream) -> Swift.Bool {
            guard let token = tree.token(at: position),
                let parameter = sequence(first: Syntax(token), next: \.parent).lazy.compactMap({ $0.as(FunctionParameterSyntax.self) }).first,
                let key = Rule.Source.Surface.Parameters.key(of: parameter)
            else { return false }
            return upstream.parameters.contains(key)
        }

        private func witnesses(at position: AbsolutePosition, in upstream: Rule.Repository.Standing.Upstream) -> Swift.Bool {
            guard let token = tree.token(at: position),
                let member = sequence(first: Syntax(token), next: \.parent).lazy
                    .compactMap({ $0.as(MemberBlockItemSyntax.self) }).first,
                let shape = Rule.Source.Surface.Walker.shapes(of: member.decl)
                    .first(where: { $0.parts.contains { Rule.Source.Surface.Declaration.holds($0, position) } }),
                let owner = Rule.Source.Surface.Conformances.owner(of: Syntax(member))
            else { return false }
            var conformances = Rule.Source.Surface.Conformances(inherits: upstream.inherits)
            conformances.read(tree)
            return conformances.protocols(of: owner).contains { upstream.requirements.contains("\($0)|\(shape.text)") }
        }
    }

    extension Rule.Source.Surface.Page {
        static func read(_ path: Git.Path, at root: Swift.String) -> Self? {
            let parsed: File_System::File.Path
            do { parsed = try File_System::File.Path(root + path.description) } catch { return nil }
            do throws(Either<File_System::File.System.Read.Full.Error, Never>) {
                let bytes: [Swift.UInt8] = try File_System::File.System.Read.Full.read(from: parsed) { span in
                    var result: [Swift.UInt8] = []
                    result.reserveCapacity(span.count)
                    for index in span.indices { result.append(Swift.UInt8(bitPattern: span[index])) }
                    return result
                }
                return .init(path: path, text: Swift.String(decoding: bytes, as: Swift.UTF8.self))
            } catch {
                return nil
            }
        }
    }
#endif
