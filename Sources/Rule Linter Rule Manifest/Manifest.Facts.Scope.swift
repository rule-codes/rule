#if Command
    extension Manifest.Facts {
        internal struct Scope {
            var path: [Swift::String] = []
            var requirements: [Swift::String] = []
            var conditions: [Swift::String] = []
            var publicByDefault = false
        }
    }
#endif
