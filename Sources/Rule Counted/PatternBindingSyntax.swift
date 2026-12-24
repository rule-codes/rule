#if Command
    package import SwiftSyntax

    extension PatternBindingSyntax {
        package var isStored: Swift.Bool {
            guard let accessors = accessorBlock?.accessors else { return true }
            guard case .accessors(let list) = accessors else { return false }
            return list.allSatisfy { ["willSet", "didSet"].contains($0.accessorSpecifier.text) }
        }
    }
#endif
