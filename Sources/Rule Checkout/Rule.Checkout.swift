public import Git
public import Rule

extension Rule {
    public struct Checkout: Swift.Sendable, Swift.Hashable {
        public let repository: Rule.Repository.Slug
        public let folder: Git.Path?
        public let dependencies: [Swift.String]
        public let targets: [Swift.String]
        public let kinds: [Rule.Source.Kind]
        public let leaf: Leaf?
        public let inferred: Swift.Bool
        public let store: Swift.Bool
        public let facts: [Target]

        public init(
            repository: Rule.Repository.Slug,
            folder: Git.Path? = nil,
            dependencies: some Swift.Sequence<Swift.String> = [],
            targets: some Swift.Sequence<Swift.String> = [],
            kinds: some Swift.Sequence<Rule.Source.Kind> = [],
            leaf: Leaf? = nil,
            inferred: Swift.Bool = false,
            store: Swift.Bool = false,
            facts: some Swift.Sequence<Target> = []
        ) {
            self.repository = repository
            self.folder = folder
            self.dependencies = Swift.Set(dependencies).sorted()
            self.targets = Swift.Set(targets).sorted()
            let kinds = Swift.Set(kinds)
            self.kinds = Rule.Source.Kind.allCases.filter(kinds.contains)
            self.leaf = leaf
            self.inferred = inferred
            self.store = store
            self.facts = facts.sorted { $0.name < $1.name }
        }
    }
}

extension Rule.Checkout {
    public var bare: Self {
        Self(repository: repository, folder: folder, dependencies: dependencies, targets: targets, kinds: kinds)
    }

    public var query: Swift.String {
        var fields: [(Key, Swift.String)] = [(.repository, repository.description)]
        var read: [(Query.Fact, Swift.String)] = []
        if let folder { fields.append((.folder, folder.description)) }
        fields += dependencies.map { (.dependency, $0) }
        fields += targets.map { (.target, $0) }
        fields += kinds.map { (.kind, "\($0)") }
        if let leaf { read.append((.leaf, leaf.rawValue)) }
        if inferred { read.append((.inferred, "true")) }
        if store { read.append((.store, "true")) }
        for target in facts {
            read.append((.read, target.name))
            read += target.own.map { (.own, "\(target.name)/\($0)") }
            read += target.reach.map { (.reach, "\(target.name)/\($0)") }
            if let tested = target.tested { read.append((.tested, "\(target.name)/\(tested)")) }
        }
        let stated = fields.map { "\($0.0)=\(Query.encoded($0.1))" } + read.map { "\($0.0)=\(Query.encoded($0.1))" }
        return stated.joined(separator: "&")
    }

    public init(query: some Swift.StringProtocol) throws(Rule.Error) {
        var repository: Rule.Repository.Slug?
        var folder: Git.Path??
        var dependencies: [Swift.String] = []
        var targets: [Swift.String] = []
        var kinds: [Rule.Source.Kind] = []
        var leaf: Leaf?
        var inferred = false
        var store = false
        var facts = Facts()
        for field in query.split(separator: "&") {
            let pair = field.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            let name = try Query.decoded(pair[0])
            let value = try Query.decoded(pair.count == 2 ? pair[1] : "")
            if let fact = Query.Fact.allCases.first(where: { "\($0)" == name }) {
                switch fact {
                case .leaf:
                    guard leaf == nil else { throw .configuration("the query names the leaf twice") }
                    guard let known = Leaf(rawValue: value) else {
                        let names = Leaf.allCases.map(\.rawValue).joined(separator: ", ")
                        throw .configuration("the query's leaf \(value) is no kind of leaf; it is one of \(names)")
                    }
                    leaf = known

                case .inferred:
                    guard value == "true" else { throw .configuration("the query's inferred \(value) is not true") }
                    inferred = true

                case .store:
                    guard value == "true" else { throw .configuration("the query's store \(value) is not true") }
                    store = true

                case .read:
                    facts.read(value)

                case .own, .reach, .tested:
                    let parts = value.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false).map(Swift.String.init)
                    guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty else {
                        throw .configuration("the query's \(name) \(value) is not target/name")
                    }
                    facts.add(fact, parts[1], to: parts[0])
                }
                continue
            }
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
        self.init(
            repository: repository,
            folder: folder.flatMap(\.self),
            dependencies: dependencies,
            targets: targets,
            kinds: kinds,
            leaf: leaf,
            inferred: inferred,
            store: store,
            facts: facts.targets
        )
    }
}
