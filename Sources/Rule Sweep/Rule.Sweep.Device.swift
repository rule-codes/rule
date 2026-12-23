#if Command
    import JSON
    internal import Rule

    extension Rule.Sweep {
        package enum Device: Swift.String, Swift.CaseIterable, Swift.Sendable {
            case ios
            case tvos
            case watchos
            case visionos
        }
    }

    extension Rule.Sweep.Device {
        package var destination: Swift.String {
            switch self {
            case .ios: "iOS"
            case .tvos: "tvOS"
            case .watchos: "watchOS"
            case .visionos: "visionOS"
            }
        }

        package func admits(_ platforms: [Swift.String]) -> Swift.Bool {
            platforms.isEmpty || platforms.contains("apple") || platforms.contains(rawValue)
        }

        package static func scheme(listed text: Swift.String) -> Swift.String? {
            let listed: JSON
            do { listed = try JSON.parse(Swift.String(text.drop { $0 != "{" })) } catch { return nil }
            let holder = listed["workspace"].isObject ? listed["workspace"] : listed["project"]
            let schemes = (holder["schemes"].array ?? []).map { Swift.String($0) }
            if let whole = schemes.first(where: { $0.hasSuffix("-Package") }) { return whole }
            return schemes.count == 1 ? schemes[0] : nil
        }
    }
#endif
