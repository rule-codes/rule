#if Command
    extension Manifest.Traits.Visitor {
        struct List {
            let start: Swift::Int
            let end: Swift::Int
            let elements: [Element]
        }
    }

    extension Manifest.Traits.Visitor.List {
        var names: [Swift::String] { elements.map(\.name) }
    }
#endif
