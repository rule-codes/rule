#if Command
    import Product_Macro
    import Rule

    extension Rule.Application.Sweep.Container {
        @Memberwise
        package struct Room: Swift.Sendable, Swift.Equatable {
            package var memory: Swift.Int
            package var total: Swift.Int
        }
    }

    extension Rule.Application.Sweep.Container.Room {
        package init?(meminfo: Swift.String) {
            func kilobytes(_ field: Swift.String) -> Swift.Int? {
                let line = meminfo.split(separator: "\n").first { $0.hasPrefix("\(field):") }
                return line?.split(whereSeparator: \.isWhitespace).dropFirst().first.flatMap { Swift.Int($0) }
            }
            guard let machine = kilobytes("MemTotal"), machine > 0 else { return nil }
            let memory = machine / 6 * 5
            self.init(memory: memory, total: memory + (kilobytes("SwapTotal") ?? 0))
        }
    }
#endif
