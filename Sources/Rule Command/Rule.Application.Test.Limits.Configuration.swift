#if Command
    import Rule

    extension Rule.Application.Test.Limits {
        enum Configuration: Swift.String {
            case release
            case debug
        }
    }

    extension Rule.Application.Test.Limits.Configuration {
        var build: [Swift.String] {
            let testing = self == .release ? ["-Xswiftc", "-enable-testing"] : []
            return ["build", "--build-tests", "-c", rawValue, "--enable-all-traits"] + testing
        }

        var folder: Swift.String {
            switch self {
            case .release: "Release"
            case .debug: "Debug"
            }
        }
    }
#endif
