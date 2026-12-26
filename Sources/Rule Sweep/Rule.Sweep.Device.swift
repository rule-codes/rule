#if Command
    import JSON
    package import Rule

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

        package static func named(_ platforms: Swift.String) -> [Rule.Sweep.Device] {
            let devices = platforms.split(separator: ",", omittingEmptySubsequences: false).map { Self(rawValue: Swift.String($0)) }
            let known = devices.compactMap { $0 }
            return known.count == devices.count && Swift.Set(known).count == known.count ? known : []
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
