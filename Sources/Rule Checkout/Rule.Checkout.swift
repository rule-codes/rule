public import Git
public import Rule

extension Rule {
    public struct Checkout: Swift.Sendable, Swift.Hashable {
        public let repository: Rule.Repository.Slug
        public let folder: Git.Path?
        public let dependencies: [Swift.String]
        public let targets: [Swift.String]
        public let kinds: [Rule.Source.Kind]

        public init(
            repository: Rule.Repository.Slug,
            folder: Git.Path? = nil,
            dependencies: some Swift.Sequence<Swift.String> = [],
            targets: some Swift.Sequence<Swift.String> = [],
            kinds: some Swift.Sequence<Rule.Source.Kind> = []
        ) {
            self.repository = repository
            self.folder = folder
            self.dependencies = Swift.Set(dependencies).sorted()
            self.targets = Swift.Set(targets).sorted()
            let kinds = Swift.Set(kinds)
            self.kinds = Rule.Source.Kind.allCases.filter(kinds.contains)
        }
    }
}

extension Rule.Checkout {
    public var query: Swift.String {
        var fields: [(Key, Swift.String)] = [(.repository, repository.description)]
        if let folder { fields.append((.folder, folder.description)) }
        fields += dependencies.map { (.dependency, $0) }
        fields += targets.map { (.target, $0) }
        fields += kinds.map { (.kind, "\($0)") }
        return fields.map { "\($0.0)=\(Query.encoded($0.1))" }.joined(separator: "&")
    }

    public init(query: some Swift.StringProtocol) throws(Rule.Error) {
        var repository: Rule.Repository.Slug?
        var folder: Git.Path??
        var dependencies: [Swift.String] = []
        var targets: [Swift.String] = []
        var kinds: [Rule.Source.Kind] = []
        for field in query.split(separator: "&") {
            let pair = field.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            let name = try Query.decoded(pair[0])
            let value = try Query.decoded(pair.count == 2 ? pair[1] : "")
            guard let key = Key.allCases.first(where: { "\($0)" == name }) else {
                throw .configuration("the query names \(name), which is no field of a checkout")
            }
            switch key {
            case .repository:
                guard repository == nil else { throw .configuration("the query names the repository twice") }
                guard let slug = Rule.Repository.Slug(value) else {
                    throw .configuration("the query's repository \(value) is not owner/name")
                }
                repository = slug

            case .folder:
                guard folder == nil else { throw .configuration("the query names the folder twice") }
                guard !value.isEmpty, value != "." else {
                    folder = .some(nil)
                    continue
                }
                guard let path = Git.Path(rawValue: value) else {
                    throw .configuration("the query's folder \(value) is no path inside a repository")
                }
                folder = path

            case .dependency:
                dependencies.append(value)

            case .target:
                targets.append(value)

            case .kind:
                guard let kind = Rule.Source.Kind.allCases.first(where: { "\($0)" == value }) else {
                    let names = Rule.Source.Kind.allCases.map { "\($0)" }.joined(separator: ", ")
                    throw .configuration("the query's kind \(value) is no kind of file; it is one of \(names)")
                }
                kinds.append(kind)
            }
        }
        guard let repository else { throw .configuration("the query names no repository") }
        self.init(repository: repository, folder: folder.flatMap(\.self), dependencies: dependencies, targets: targets, kinds: kinds)
    }
}
