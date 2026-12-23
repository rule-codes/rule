#if Command
    internal import File_System
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftParser
    internal import SwiftSyntax
    internal import Synchronization

    extension Lint.SQL.Module {
        struct Helper: Sendable {
            var labels: [Swift::String]
            var defaulted: [Swift::Bool]
            var queries: Swift::Bool
            var executesOnly: Swift::Bool
            var returnsRows: Swift::Bool
        }
    }

    extension Lint.SQL.Module.Helper {

        func accepts(_ call: [Swift::String]) -> Swift::Bool {
            var next = 0
            for label in call {
                while next < labels.count, labels[next] != label, defaulted[next] { next += 1 }
                guard next < labels.count, labels[next] == label else { return false }
                next += 1
            }
            while next < labels.count {
                if !defaulted[next] { return false }
                next += 1
            }
            return true
        }
    }
#endif
