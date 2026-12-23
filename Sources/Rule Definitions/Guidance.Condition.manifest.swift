#if Command
    public import Lint_Place

    extension Guidance.Condition<Lint.Place> {
        public static var manifest: Self {
            .holds(Guidance.Fact("in a package manifest", test: Predicate { $0.isManifest }))
        }

        public static var atPackageRoot: Self {
            .holds(Guidance.Fact("at the root of the package", test: Predicate { $0.components.count <= 1 }))
        }

        public static var rootManifest: Self {
            .holds(Guidance.Fact("in the root Package.swift", test: Predicate { $0.components == ["Package.swift"] }))
        }
    }

    extension Lint.Place {
        fileprivate var components: [Swift::Substring] { path.portable.split(separator: "/").filter { $0 != "." } }

        fileprivate var isManifest: Swift::Bool {
            let parts = path.portable.split(separator: "/", omittingEmptySubsequences: true)
            guard let filename = parts.last, !parts.dropLast().contains(where: { $0 == "Sources" || $0 == "Plugins" }) else {
                return false
            }
            return filename == "Package.swift" || (filename.hasPrefix("Package@swift-") && filename.hasSuffix(".swift"))
        }
    }
#endif
