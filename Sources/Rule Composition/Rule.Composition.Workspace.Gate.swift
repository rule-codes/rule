#if Command
    internal import File_System
    internal import Rule
    internal import SwiftParser
    internal import SwiftSyntax

    extension Rule.Composition.Workspace {
        struct Gate: Swift.Sendable, Swift.Equatable {
            let declared: Swift.Set<Swift.String>
            let on: Swift.Set<Swift.String>
        }
    }

    extension Rule.Composition.Workspace.Gate {
        func isShut(_ folder: Swift.String) throws(Rule.Error) -> Swift.Bool {
            let path = try Rule.Composition.path(folder)
            guard !declared.isSubset(of: on), File(path).stat.isDirectory else { return false }
            let entries: [File.Directory.Entry]
            do throws(File.Directory.Walk.Error) {
                entries = try File.Directory(path).walk()
            } catch {
                throw .filesystem("cannot list \(folder): \(error)")
            }
            let visitor = Visitor(gate: self)
            for entry in entries where entry.type == .file && Swift.String(lossy: entry.name).hasSuffix(".swift") {
                guard let file = entry.validPath else { continue }
                visitor.walk(Parser.parse(source: try Rule.Composition.text(at: file)))
            }
            return visitor.shut > 0 && visitor.open == 0
        }

        func holds(_ condition: ExprSyntax) -> Swift.Bool? {
            if let name = condition.as(DeclReferenceExprSyntax.self)?.baseName.text {
                return declared.contains(name) ? on.contains(name) : nil
            }
            if let negated = condition.as(PrefixOperatorExprSyntax.self), negated.operator.text == "!" {
                return holds(negated.expression).map { !$0 }
            }
            if let group = condition.as(TupleExprSyntax.self), group.elements.count == 1, let inner = group.elements.first {
                return holds(inner.expression)
            }
            guard let sequence = condition.as(SequenceExprSyntax.self) else { return nil }
            return holds(sequence.elements.map { $0 }[...])
        }

        private func holds(_ sequence: ArraySlice<ExprSyntax>) -> Swift.Bool? {
            for (sign, decisive) in [("||", true), ("&&", false)] {
                let parts = sequence.split { $0.as(BinaryOperatorExprSyntax.self)?.operator.text == sign }
                guard parts.count > 1 else { continue }
                let values = parts.map { holds($0) }
                if values.contains(decisive) { return decisive }
                return values.contains(nil) ? nil : !decisive
            }
            guard sequence.count == 1, let single = sequence.first else { return nil }
            return holds(single)
        }
    }
#endif
