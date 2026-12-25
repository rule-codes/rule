#if Command
    package import Rule

    extension Rule.Fork.Difference {
        package enum Platform: Swift.String, Swift.CaseIterable {
            case linux = "Linux"
            case macOS
            case windows = "Windows"
        }
    }

    extension Rule.Fork.Difference.Platform {
        package static var current: Rule.Fork.Difference.Platform {
            #if os(Windows)
                .windows
            #elseif canImport(Darwin)
                .macOS
            #else
                .linux
            #endif
        }
    }
#endif
