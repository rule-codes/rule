#if Command
    package import Rule

    extension Rule.Catalog {
        package struct Request: Sendable, Equatable {
            package let bundle: Swift::String
            package let kinds: [Rule.Source.Kind]
            package let brief: Swift::Bool

            package init(bundle: Swift::String, kinds: [Rule.Source.Kind] = [], brief: Swift::Bool = false) {
                self.bundle = bundle
                self.kinds = kinds
                self.brief = brief
            }
        }
    }

    extension Rule.Catalog.Request {
        package static let short: Swift::String = "brief"

        package static let usage: Swift::String = {
            let kinds = Rule.Source.Kind.allCases.map { "\($0)" }.joined(separator: " | ")
            return "usage: \(Rule.Catalog.option) <bundle> [\(kinds)], or \(Rule.Catalog.option) <bundle> [\(kinds)]... \(short)"
        }()

        package init(arguments: [Swift::String]) throws(Rule.Error) {
            let brief = arguments.count > 1 && arguments.last == Self.short
            let named = arguments.dropFirst().dropLast(brief ? 1 : 0)
            guard let bundle = arguments.first, !bundle.isEmpty, brief || named.count <= 1 else {
                throw .configuration(Self.usage)
            }
            var kinds: [Rule.Source.Kind] = []
            for name in named {
                guard let kind = Rule.Source.Kind(rawValue: name) else {
                    throw .configuration("unknown kind of file '\(name)'; \(Self.usage)")
                }
                kinds.append(kind)
            }
            self.init(bundle: bundle, kinds: kinds, brief: brief)
        }
    }
#endif
