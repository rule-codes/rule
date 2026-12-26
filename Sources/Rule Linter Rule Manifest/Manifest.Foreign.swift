#if Command
    package import Git

    extension Manifest {
        package enum Foreign {}
    }

    extension Manifest.Foreign {
        package static let admitted: Swift::Set<Swift::String> = ["swiftlang/swift-syntax"]

        package static let exceptions: [Manifest.Foreign.Exception] = [
            .init(dependency: "apple/swift-crypto", issue: "rule-codes/Issues#207"),
            .init(dependency: "apple/swift-nio", issue: "rule-codes/Issues#208"),
            .init(dependency: "apple/swift-http-types", issue: "rule-codes/Issues#208"),
            .init(dependency: "hummingbird-project/hummingbird", issue: "rule-codes/Issues#208"),
            .init(dependency: "swift-server/async-http-client", issue: "rule-codes/Issues#208"),
            .init(dependency: "apple/swift-log", issue: "rule-codes/Issues#208"),
            .init(dependency: "vapor/postgres-nio", issue: "rule-codes/Issues#209"),
            .init(dependency: "apple/swift-argument-parser", issue: "rule-codes/Issues#210"),
        ]

        package static func coordinate(_ url: Git.Remote.Location) -> Swift::String? {
            var rest = Swift::Substring(url.description)
            for scheme in ["https://", "http://", "ssh://", "git://"] where rest.hasPrefix(scheme) {
                rest = rest.dropFirst(scheme.count)
            }
            if let at = rest.firstIndex(of: "@"), !rest[..<at].contains("/") {
                rest = rest[rest.index(after: at)...]
            }
            guard let separator = rest.firstIndex(where: { $0 == "/" || $0 == ":" }) else { return nil }
            let host = rest[..<separator].lowercased()
            let path = rest[rest.index(after: separator)...].split(separator: "/", omittingEmptySubsequences: true)
            guard host == "github.com", let owner = path.first else { return nil }
            guard path.count > 1 else { return owner.lowercased() }
            var name = Swift::Substring(path[1])
            if name.lowercased().hasSuffix(".git") { name = name.dropLast(4) }
            return "\(owner.lowercased())/\(name.lowercased())"
        }
    }
#endif
