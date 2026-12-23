#if Command
    public import Lint_Place

    extension Guidance.Condition<Lint.Place> {
        public static var shippedTarget: Self {
            .holds(Guidance.Fact("in a target under Sources/", test: Predicate { $0.isInTarget(below: ["Sources", "Tests"], is: "Sources") }))
        }

        public static var hostOrSourceTarget: Self {
            .holds(
                Guidance.Fact(
                    "under Hosts/ or in a target under Sources/",
                    test: Predicate { $0.folders.contains("Hosts") || $0.isInTarget(below: ["Sources"], is: "Sources") }
                )
            )
        }

        public static var manifestFile: Self {
            .holds(
                Guidance.Fact(
                    "in a file named as a package manifest",
                    test: Predicate { place in
                        guard let name = place.components.last else { return false }
                        return name == "Package.swift" || (name.hasPrefix("Package@swift-") && name.hasSuffix(".swift"))
                    }
                )
            )
        }

        public static var projectOrRootManifest: Self {
            .holds(
                Guidance.Fact(
                    "in an Xcode project file or the root Package.swift",
                    test: Predicate { $0.path.portable.hasSuffix(".pbxproj") || $0.components == ["Package.swift"] }
                )
            )
        }
    }

    extension Lint.Place {
        fileprivate var components: [Swift::Substring] { path.portable.split(separator: "/").filter { $0 != "." } }

        fileprivate var folders: Swift::ArraySlice<Swift::Substring> { components.dropLast() }

        fileprivate func isInTarget(below anchors: Swift::Set<Swift::Substring>, is folder: Swift::Substring) -> Swift::Bool {
            let parts = components
            guard let anchor = parts.dropLast().firstIndex(where: anchors.contains) else { return false }
            return anchor + 2 < parts.count && parts[anchor] == folder
        }
    }
#endif
