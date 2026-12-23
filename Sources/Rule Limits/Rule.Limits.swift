#if Command
    package import Rule

    extension Rule {
        package enum Limits {}
    }

    extension Rule.Limits {
        package static let package: Swift.Duration = .seconds(1)

        package static let test: Swift.Duration = .milliseconds(200)

        package static let runaway: Swift.Int = 60

        package static let reruns: Swift.Int = 3

        package static let nothing: Swift.String = "^NoSuchTestAnywhere$"

        package static let untested: Swift.Int32 = 69

        package static func status(_ code: Swift.Int32) -> Swift.Int32 { code == untested ? 0 : code }

        package static func isLive(target: Swift.String) -> Swift.Bool { target.hasSuffix(" Live Tests") }

        package static func spelled(_ duration: Swift.Duration) -> Swift.String {
            let (seconds, attoseconds) = duration.components
            return "\(seconds * 1000 + attoseconds / 1_000_000_000_000_000) ms"
        }
    }
#endif
