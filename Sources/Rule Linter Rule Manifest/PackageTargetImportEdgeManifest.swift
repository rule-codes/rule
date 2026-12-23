#if Command
    package struct PackageTargetImportEdgeManifest {
        package var targets: [Manifest.Target] = []

        package var products: [Swift::String: Swift::Set<Swift::String>] = [:]

        internal var urlDependencies: [Swift::String] = []

        internal var pathDependencies: [Swift::String] = []
    }
#endif
