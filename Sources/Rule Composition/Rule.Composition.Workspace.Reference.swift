#if Command
    internal import Rule

    extension Rule.Composition.Workspace {
        package struct Reference: Swift.Sendable, Swift.Equatable {
            package let name: Swift.String
            package let container: Swift.String
            package let identifier: Swift.String
            package let product: Swift.String

            package init(name: Swift.String, container: Swift.String, identifier: Swift.String? = nil, product: Swift.String? = nil) {
                self.name = name
                self.container = container
                self.identifier = identifier ?? name
                self.product = product ?? name
            }
        }
    }

    extension Rule.Composition.Workspace.Reference {
        func xml(indent: Swift.Int) -> Swift.String {
            let pad = Swift.String(repeating: " ", count: indent)
            return """
                \(pad)<BuildableReference
                \(pad)   BuildableIdentifier = "primary"
                \(pad)   BlueprintIdentifier = "\(identifier)"
                \(pad)   BuildableName = "\(product)"
                \(pad)   BlueprintName = "\(name)"
                \(pad)   ReferencedContainer = "container:\(container)">
                \(pad)</BuildableReference>
                """
        }
    }
#endif
