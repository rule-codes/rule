#if Command
    public import Lint_Place

    extension Lint.SQL {

        public struct Exception: Sendable, Hashable {

            public let file: Swift::String

            public let declaration: Swift::String

            public let sites: Swift::UInt

            public let reason: Swift::String

            package let label: Swift::String

            public init(
                file: Swift::String,
                declaration: Swift::String,
                sites: Swift::UInt = 1,
                reason: Swift::String
            ) {
                self.file = file
                self.declaration = declaration
                self.sites = sites
                self.reason = reason
                self.label = "`\(declaration)` in `\(file)`"
            }
        }
    }
#endif
