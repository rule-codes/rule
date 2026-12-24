#if Command
    internal import File_System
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

            package init(path: Swift.String, text: Swift.String) {
                let tree = Parser.parse(source: text)
                var walker = Walker()
                walker.walk(tree.statements, in: .file)
                self.target = Rule.Source.Surface.target(of: path)
                self.walker = walker
                self.tree = Syntax(tree)
                self.locks = Locks(of: Syntax(tree))
                self.converter = SourceLocationConverter(fileName: path, tree: tree)
            }
        }
    }

    extension Rule.Source.Surface.Page {
        static let importing: Swift.Set<Swift.String> = ["foundation import", "platform framework import"]
        static let inheriting: Swift.Set<Swift.String> = ["foundation import"]
        static let filing: Swift.Set<Swift.String> = ["extension file naming"]
        static let witnessing: Swift.Set<Swift.String> = ["existential parameter"]
        static let locking: Swift.Set<Swift.String> = ["legacy lock", "nonstandard lock"]
        static let yielding: Swift.Set<Swift.String> = ["task sleep"]

        package func passes(
            rule: Swift.String,
            line: Swift.Int,
            column: Swift.Int,
            in upstream: Rule.Repository.Standing.Upstream
        ) -> Swift.Bool {
            guard line > 0, column > 0, !Self.filing.contains(rule) else { return false }
            if rule == "empty target" { return target.map(upstream.targets.contains) ?? false }
            let position = converter.position(ofLine: line, column: column)
            if Self.locking.contains(rule), let owner = locks.site(at: position) {
                return owner.map(upstream.locks.contains) ?? false
            }
            guard Self.importing.contains(rule) else {
                if walker.declarations.contains(where: { $0.passes(at: position, in: upstream) }) { return true }
                if Self.yielding.contains(rule) { return yields(at: position, in: upstream) }
                return Self.witnessing.contains(rule) && witnesses(at: position, in: upstream)
            }
            let imported = walker.imports.first { Rule.Source.Surface.Declaration.holds($0.node, position) }
            guard let imported, imported.exposed || Self.inheriting.contains(rule), let target else { return false }
            return upstream.imports[target]?.contains(imported.module) ?? false
        }
    }

    extension Rule.Source.Surface.Page {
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
        static func read(_ path: Swift.String, at root: Swift.String) -> Self? {
            let parsed: File_System::File.Path
            do { parsed = try File_System::File.Path(root + path) } catch { return nil }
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
