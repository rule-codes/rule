#if Command
    internal import Git
    public import Package_Manager
    public import Package_Manager_Model
    public import Rule

    extension Rule.Repository.Policy {
        public enum Branch {}
    }

    extension Rule.Repository.Policy.Branch {
        public static func findings(
            in dependencies: [Package.Manifest.Dependency.Repository],
            organizations: Swift.Set<Swift.String>
        ) -> [Finding] {
            dependencies.compactMap { dependency in
                guard let branch = dependency.branch, branch != "main",
                    let organization = organization(of: dependency.url),
                    organizations.contains(organization)
                else { return nil }
                return .init(
                    document: dependency.document,
                    url: dependency.url,
                    branch: branch
                )
            }.sorted {
                ($0.document, $0.url.text, $0.branch) < ($1.document, $1.url.text, $1.branch)
            }
        }

        private static func organization(of url: Package.Manifest.Dependency.Location) -> Swift.String? {
            var value = url.text[...]
            if let colon = value.firstIndex(of: ":") {
                value = value[value.index(after: colon)...]
            }
            let components = value.split(separator: "/")
            guard components.count >= 2 else { return nil }
            return Swift.String(components[components.count - 2]).lowercased()
        }
    }
#endif
