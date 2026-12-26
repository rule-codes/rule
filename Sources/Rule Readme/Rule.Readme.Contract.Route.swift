#if Command
    import Rule

    extension Rule.Readme.Contract {
        struct Route: Sendable, Hashable {
            var method: Swift.String?
            var parts: [Part]
            var isUnread = false
        }
    }

    extension Rule.Readme.Contract.Route {
        func path(naming parameters: [Swift.String]) -> Swift.String {
            var base = ""
            var segments: [Swift.String] = []
            var queries: [Swift.String] = []
            var index = 0
            for part in parts {
                let positional = index < parameters.count ? parameters[index] : "value"
                switch part {
                case .base(let text):
                    base = text

                case .literal(let text):
                    segments.append(text)

                case .value(let name, let ending):
                    segments.append("{\(name ?? positional)}\(ending)")
                    index += 1

                case .target:
                    return "{\(positional)}"

                case .query(let name, let value):
                    queries.append(value.isEmpty ? name : "\(name)=\(value)")
                }
            }
            let query = queries.isEmpty ? "" : "?" + queries.joined(separator: "&")
            return base + "/" + segments.joined(separator: "/") + query
        }
    }
#endif
