#if Command
    package import Rule_Manifest

    extension Manifest.Graph.Dependency {
        package var owner: Swift::String? { location.flatMap(manifestForeignPackageOwner) }
    }
#endif
