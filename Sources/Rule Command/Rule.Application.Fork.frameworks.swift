#if Command
    import Rule

    extension Rule.Application.Fork {
        static func frameworks(until end: Swift.ContinuousClock.Instant) async throws(Rule::Rule.Error) -> [Swift.String] {
            #if os(macOS)
                let shown = try await Rule.Application.Sweep.step(["xcrun", "--sdk", "macosx", "--show-sdk-platform-path"], until: end)
                guard shown.code == 0, let platform = shown.out.split(separator: "\n").first else {
                    throw .process("xcrun names no platform folder: \(shown.err.prefix(400))")
                }
                return [
                    "DYLD_FRAMEWORK_PATH=\(platform)/Developer/Library/Frameworks",
                    "DYLD_LIBRARY_PATH=\(platform)/Developer/usr/lib",
                ]
            #else
                return []
            #endif
        }
    }
#endif
