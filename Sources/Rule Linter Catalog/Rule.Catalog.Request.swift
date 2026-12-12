public import Rule

extension Rule.Catalog {
    public struct Request: Sendable, Equatable {
        public let bundle: Swift::String
        public let kind: Rule.Source.Kind?

        public init(bundle: Swift::String, kind: Rule.Source.Kind? = nil) {
            self.bundle = bundle
            self.kind = kind
        }
    }
}

extension Rule.Catalog.Request {
    public static let usage: Swift::String =
        "usage: \(Rule.Catalog.option) <bundle> ["
        + Rule.Source.Kind.allCases.map { "\($0)" }.joined(separator: " | ") + "]"

    public init(arguments: [Swift::String]) throws(Rule.Error) {
        guard let bundle = arguments.first, !bundle.isEmpty, arguments.count <= 2 else {
            throw .configuration(Self.usage)
        }
        guard arguments.count == 2 else {
            self.init(bundle: bundle)
            return
        }
        guard let kind = Rule.Source.Kind(rawValue: arguments[1]) else {
            throw .configuration("unknown kind of file '\(arguments[1])'; \(Self.usage)")
        }
        self.init(bundle: bundle, kind: kind)
    }
}
