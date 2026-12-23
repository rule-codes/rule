#if Command
    package import Rule

    extension Rule.Source.Policy {
        package enum Platform: Sendable, CaseIterable {
            case linuxX86_64
            case macOSARM64
        }
    }

    extension Rule.Source.Policy.Platform {
        package var token: Swift.String {
            switch self {
            case .linuxX86_64: "linux-x86_64"
            case .macOSARM64: "macos-arm64"
            }
        }

        package static var host: Rule.Source.Policy.Platform? {
            #if os(macOS) && arch(arm64)
                .macOSARM64
            #elseif os(Linux) && arch(x86_64)
                .linuxX86_64
            #else
                nil
            #endif
        }
    }
#endif
