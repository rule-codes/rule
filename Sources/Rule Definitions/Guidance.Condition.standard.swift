#if Command
    public import Lint_Place
    internal import Rule

    extension Guidance.Condition<Lint.Place> {
        public static var standard: Self {
            .holds(
                Guidance.Fact(
                    "in a standard whose place in the fleet is known",
                    test: Predicate { $0.repository?.kind == "standard" && $0.repository?.namespaces != nil }
                )
            )
        }

        public static var titleTarget: Self {
            .holds(
                Guidance.Fact(
                    "in the target that has the name of its repository",
                    test: Predicate { place in place.repository.map { $0.words == place.targetWords } ?? false }
                )
            )
        }
    }

    extension Lint.Place {
        fileprivate var targetWords: [Swift::String]? {
            target?.split { $0 == " " || $0 == "-" }.map { $0.lowercased() }
        }
    }

    extension Lint.Place.Repository {
        public var words: [Swift::String] {
            let name = Rule.Repository.Name.namespace(name) ?? name.lowercased()
            return (name.hasPrefix("swift-") ? Swift::String(name.dropFirst(6)) : name)
                .split(separator: "-")
                .map { Swift::String($0) }
        }
    }
#endif
