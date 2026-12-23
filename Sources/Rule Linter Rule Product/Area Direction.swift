#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftParser
    internal import SwiftSyntax

    internal struct `Area Direction` {
        let root: Swift::String
        let areas: [Swift::String]
        let index: Swift::Int
    }

    extension `Area Direction` {
        init?(_ source: borrowing Lint.Source.Parsed) {
            guard let name = source.path.underlying.split(separator: "/").last, name.hasSuffix(".swift") else { return nil }
            let stem = name.dropLast(".swift".count).prefix(while: { $0 != "+" && $0 != " " })
            let components = stem.split(separator: ".").map(Swift::String.init)
            guard components.count > 1, let areas = Self.declaredAreas(for: source),
                let index = areas.firstIndex(of: components[1])
            else { return nil }
            self.init(root: components[0], areas: areas, index: index)
        }

        private static func declaredAreas(for source: borrowing Lint.Source.Parsed) -> [Swift::String]? {
            let root = Lint.Rule.Scope.File.root(of: source)
            let manifest = source.index.manifest ?? root.flatMap { Lint.Rule.Scope.File.text(at: $0 + "/Package.swift") }
            guard let manifest else { return nil }
            if let areas = areas(in: manifest) { return areas }
            guard manifest.contains("path: \"..\""), let root,
                let parent = Lint.Rule.Scope.File.text(at: root + "/../Package.swift")
            else { return nil }
            return areas(in: parent)
        }

        private static func areas(in manifest: Swift::String) -> [Swift::String]? {
            for statement in Parser.parse(source: manifest).statements {
                guard let variable = statement.item.as(VariableDeclSyntax.self) else { continue }
                for binding in variable.bindings {
                    guard binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text == "areas",
                        let array = binding.initializer?.value.as(ArrayExprSyntax.self)
                    else { continue }
                    return array.elements.compactMap {
                        $0.expression.as(StringLiteralExprSyntax.self)?.representedLiteralValue
                    }
                }
            }
            return nil
        }
    }
#endif
