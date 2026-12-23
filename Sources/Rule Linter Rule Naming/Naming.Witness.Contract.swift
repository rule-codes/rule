#if Command
    internal import File_System
    internal import Lint
    internal import Lint_Rule_Scope
    internal import SwiftParser
    internal import SwiftSyntax
    internal import Synchronization

    extension Naming.Witness {
        internal struct Contract: Sendable {
            let refines: [Swift::String]
            let requirements: Swift::Set<Swift::String>
        }
    }
#endif
