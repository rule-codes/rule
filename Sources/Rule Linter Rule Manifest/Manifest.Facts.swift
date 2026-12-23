#if Command
    package import Package_Graph_Syntax
    package import SwiftSyntax

    extension Manifest {
        package struct Facts: Sendable {
            package let empty: Swift::Bool
            package let declarations: [Declaration]
            package let gate: Package.Trait.Gate
        }
    }

    extension Manifest.Facts {
        package init(tree: SourceFileSyntax) {
            var walker = Walker()
            walker.statements(tree.statements, scope: .init())
            self.empty = walker.empty
            self.declarations = walker.declarations
            self.gate = Package.Trait.Gate(statements: tree.statements)
        }
    }
#endif
