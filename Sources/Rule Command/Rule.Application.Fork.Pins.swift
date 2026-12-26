#if Command
    import File_System
    import Rule

    extension Rule.Application.Fork {
        enum Pins: Swift.Sendable, Swift.Equatable {
            case absent
            case kept
            case removed
        }
    }

    extension Rule.Application.Fork.Pins {
        static let file = "Package.resolved"

        init(of clone: Swift.String) throws(Rule::Rule.Error) {
            self = File(try Rule.Application.Compose.path("\(clone)/\(Self.file)")).stat.isFile ? .kept : .absent
        }

        mutating func remove(from clone: Swift.String, after failure: Swift.String) {
            for held in [Self.file, ".build"] { Rule.Application.Sweep.remove("\(clone)/\(held)") }
            print(
                "the original does not build with the versions its \(Self.file) pins (\(failure)), "
                    + "so it is built once more without that file"
            )
            self = .removed
        }
    }
#endif
