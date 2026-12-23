#if Command
    internal import Rule

    extension Rule.Required {
        package struct Construction: Hashable, Sendable {
            package let built: [Swift.String]
            package let declared: [Swift.String]?

            package init(built: [Swift.String], declared: [Swift.String]?) {
                self.built = built
                self.declared = declared
            }
        }
    }

    extension Rule.Required.Construction {
        package var isOfDeclaredType: Swift.Bool {
            guard let declared else { return false }
            return built.isEmpty || built.reversed().starts(with: declared.reversed()) || declared.reversed().starts(with: built.reversed())
        }

        package var isOfOpaqueType: Swift.Bool { declared == nil && !built.isEmpty }
    }
#endif
