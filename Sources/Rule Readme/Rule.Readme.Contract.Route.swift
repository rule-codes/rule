#if Command
    import Rule

    extension Rule.Readme.Contract {
        struct Route: Sendable, Hashable {
            var method: Swift.String?
            var parts: [Part]
        }
    }

    extension Rule.Readme.Contract.Route {
        func path(naming parameters: [Swift.String]) -> Swift.String {
            var segments: [Swift.String] = []
            var index = 0
            for part in parts {
                let name = index < parameters.count ? parameters[index] : "value"
                switch part {
                case .literal(let text):
                    segments.append(text)
                    continue

                case .value:
                    segments.append("{\(name)}")

                case .target:
                    return "{\(name)}"

                case .other:
                    break
                }
                index += 1
            }
            return "/" + segments.joined(separator: "/")
        }
    }
#endif
