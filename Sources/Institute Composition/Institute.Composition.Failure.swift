import File_System
public import Institute_Model
public import Package_Manager

extension Institute.Composition {
    /// The first error the compiler gives in one member's files.
    public struct Failure: Swift.Sendable, Swift.Equatable {
        public var member: Package.Name
        /// Whether the file is one of the member's tests: then the member can stay without its tests.
        public var inTests: Swift.Bool
        /// The compiler's line, from the member's directory on.
        public var message: Swift.String

        public init(member: Package.Name, inTests: Swift.Bool, message: Swift.String) {
            self.member = member
            self.inTests = inTests
            self.message = message
        }
    }
}

extension Institute.Composition {
    /// The first error in each member's files that a build's output names, in the order of the members' names.
    ///
    /// A compiler names a file by its path in the member's package of the composition (under `root`'s
    /// `packages`) or in the member's checkout, which the package links to. A file is one of the tests when it is
    /// in the directory of one of the member's test targets, or of a twin of a macro, which only tests use.
    public func failures(in output: Swift.String, root: Swift.String) -> [Failure] {
        var found: [Package.Name: Failure] = [:]
        for line in Log.plain(output).split(separator: "\n") {
            guard let path = Self.path(inError: line) else { continue }
            for member in members where found[member.name] == nil {
                let prefixes = ["\(root)/\(Self.packages)/\(member.name)/", "\(member.checkout.path)/"]
                guard let prefix = prefixes.first(where: path.hasPrefix) else { continue }
                let inside = Swift.String(path.dropFirst(prefix.count))
                let message = "\(member.name)/\(inside)" + line.dropFirst(path.count)
                found[member.name] = .init(member: member.name, inTests: member.isTest(inside), message: message)
                break
            }
        }
        return found.values.sorted { "\($0.member)" < "\($1.member)" }
    }

    /// The path of the file a compiler's error names: the text before `:<line>:<column>: error: `, when it is
    /// absolute.
    static func path(inError line: Swift.Substring) -> Swift.String? {
        guard line.hasPrefix("/"), let error = line.firstRange(of: ": error: ") else { return nil }
        var head = line[..<error.lowerBound]
        for _ in 0..<2 {
            guard let colon = head.lastIndex(of: ":"),
                !head[head.index(after: colon)...].isEmpty,
                head[head.index(after: colon)...].allSatisfy({ $0.isASCII && $0.isNumber })
            else { return nil }
            head = head[..<colon]
        }
        return Swift.String(head)
    }
}

extension Institute.Composition.Member {
    /// Whether a path in the member's directory is in one of its tests: in a test target's directory, or in a
    /// twin of a macro.
    func isTest(_ inside: Swift.String) -> Swift.Bool {
        if inside.hasPrefix("\(Institute.Composition.testable)/") { return true }
        return manifest.targets.contains { target in
            target.kind == .test && inside.hasPrefix("\(target.path?.string ?? "Tests/\(target.name)")/")
        }
    }

    /// The names of the packages the member depends on: their identities, which for a member is its name.
    public var dependencies: Swift.Set<Swift.String> {
        Swift.Set(manifest.dependencies.map { "\($0.identity)".lowercased() })
    }
}

extension Institute.Composition {
    /// The members that depend on one of `names`, directly or through other members, in the order of their names.
    /// `names` themselves are not among them.
    public static func dependents(of names: Swift.Set<Package.Name>, among members: [Member]) -> [Package.Name] {
        var reached = Swift.Set(names.map { "\($0)" })
        var found: [Package.Name] = []
        var grew = true
        while grew {
            grew = false
            for member in members where !reached.contains("\(member.name)") {
                guard !member.dependencies.isDisjoint(with: reached) else { continue }
                reached.insert("\(member.name)")
                found.append(member.name)
                grew = true
            }
        }
        return found.sorted { "\($0)" < "\($1)" }
    }
}
