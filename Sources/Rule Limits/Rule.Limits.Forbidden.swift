#if Command
    internal import Rule

    extension Rule.Limits {
        package enum Forbidden: Hashable, Sendable, CaseIterable {
            case sleep
            case clock
            case date
            case random
            case socket
            case process
        }
    }

    extension Rule.Limits.Forbidden {
        package init?(symbol: Swift.String) {
            if let named = Self.functions[symbol] {
                self = named
                return
            }
            let name = symbol.hasPrefix("_$s") ? Swift.String(symbol.dropFirst()) : symbol
            guard name.hasPrefix("$s"), !name.hasSuffix("Tu") else { return nil }
            guard let found = Self.members.first(where: { member in name.hasPrefix(member.prefix) && name.contains(member.part) }) else { return nil }
            if found.kind == .random, name.contains("5using") { return nil }
            self = found.kind
        }

        private static let functions: [Swift.String: Self] = [
            "sleep": .sleep, "usleep": .sleep, "nanosleep": .sleep, "clock_nanosleep": .sleep,
            "clock_gettime": .clock, "clock_gettime_nsec_np": .clock, "gettimeofday": .clock, "time": .clock, "mach_absolute_time": .clock,
            "mach_continuous_time": .clock,
            "swift_stdlib_random": .random, "arc4random": .random, "arc4random_buf": .random, "arc4random_uniform": .random,
            "getentropy": .random, "getrandom": .random, "rand": .random, "random": .random,
            "socket": .socket, "connect": .socket, "getaddrinfo": .socket,
            "posix_spawn": .process, "posix_spawnp": .process, "fork": .process, "vfork": .process, "execve": .process, "execvp": .process,
            "system": .process, "popen": .process,
        ]

        private static let members: [(prefix: Swift.String, part: Swift.String, kind: Self)] = [
            ("$sScT", "5sleep", .sleep),
            ("$ss15ContinuousClockV", "5sleep", .sleep),
            ("$ss15SuspendingClockV", "5sleep", .sleep),
            ("$s10Foundation6ThreadC", "5sleep", .sleep),
            ("$ss15ContinuousClockV", "3now", .clock),
            ("$ss15SuspendingClockV", "3now", .clock),
            ("$ss15ContinuousClockVABycfC", "", .clock),
            ("$ss15SuspendingClockVABycfC", "", .clock),
            ("$ss5ClockPs", "continuous", .clock),
            ("$ss5ClockPs", "suspending", .clock),
            ("$s8Dispatch", "TimeV3now", .clock),
            ("$s20FoundationEssentials4DateV", "3now", .date),
            ("$s10Foundation4DateV", "3now", .date),
            ("$s20FoundationEssentials4DateVACycfC", "", .date),
            ("$s10Foundation4DateVACycfC", "", .date),
            ("$s20FoundationEssentials4UUIDVACycfC", "", .random),
            ("$s10Foundation4UUIDVACycfC", "", .random),
            ("$ss28SystemRandomNumberGeneratorV", "4next", .random),
            ("$sS", "6random2in", .random),
            ("$ss", "6random2in", .random),
            ("$sSbs", "6random", .random),
            ("$sS", "8shuffled", .random),
            ("$sS", "7shuffle", .random),
            ("$sS", "13randomElement", .random),
            ("$s10Foundation7ProcessC", "cfc", .process),
            ("$s10Foundation7ProcessC", "3run", .process),
            ("$s20FoundationNetworking10URLSessionC", "", .socket),
        ]

        package var advice: Swift.String {
            switch self {
            case .sleep: "it sleeps: let the test advance a Clock.Test instead"
            case .clock: "it reads the real clock: give the code a Clock.Test"
            case .date: "it reads today's date: write the date in the test"
            case .random: "it draws unseeded random numbers: pass a generator with a fixed seed"
            case .socket: "it opens a socket: use the interface's test value"
            case .process: "it starts a process: use the interface's test value, or move it to the owner's Live Tests target"
            }
        }
    }
#endif
