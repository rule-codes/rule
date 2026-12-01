public import FIPS_180_4
import File_System
import Institute_Installation
public import Institute_Model

extension Institute.Planner {
    /// The linter runner one `publish-planner` run built beside a planner.
    ///
    /// The run publishes the runner's digest in an asset named for the
    /// planner's own digest, so a planner finds the runner of its own
    /// publication with one read and carries no digest of it in its source.
    public struct Linter: Hashable, Sendable {
        public let platform: Platform
        public let digest: NIST.FIPS.`180`.`4`.Digest

        public init(platform: Platform, digest: NIST.FIPS.`180`.`4`.Digest) {
            self.platform = platform
            self.digest = digest
        }
    }
}

extension Institute.Planner.Linter {
    /// The runner's asset, named by its own digest.
    public var name: Swift.String {
        // swift-linter:disable:next raw value access
        // REASON: a platform's raw value is how this package's assets spell it.
        "institute-linter-runner-\(platform.rawValue)-\(digest.hex)"
    }

    /// The address every `ci-binaries` asset is downloaded from.
    public static var base: Swift.String {
        "https://github.com/\(Institute.Planner.publisher)/releases/download/\(Institute.Planner.tag)"
    }

    /// The asset that names the runner published with the planner whose
    /// binary hashes to `planner`.
    public static func asset(
        of planner: NIST.FIPS.`180`.`4`.Digest,
        on platform: Institute.Planner.Platform
    ) -> Swift.String {
        // swift-linter:disable:next raw value access
        // REASON: a platform's raw value is how this package's assets spell it.
        "LINTER-\(platform.rawValue)-\(planner.hex)"
    }

    /// The runner published with the planner that runs this process.
    public static func running() throws(Institute.Error) -> Self {
        guard let platform = Institute.Planner.Platform.host else {
            throw .configuration("no linter runner is published for this platform")
        }
        let running = try Institute.Installation.running()
        do throws(Institute.Planner.Error) {
            return try Institute.Planner.Release.published.linter(
                of: Institute.Planner.digest(of: Institute.Planner.read(running.path)),
                on: platform
            )
        } catch {
            throw .configuration("cannot tell this planner's linter runner: \(error)")
        }
    }
}

extension Institute.Planner.Release {
    /// The runner published with the planner whose binary hashes to
    /// `planner`: the one digest its `LINTER` asset carries.
    public func linter(
        of planner: NIST.FIPS.`180`.`4`.Digest,
        on platform: Institute.Planner.Platform
    ) throws(Institute.Planner.Error) -> Institute.Planner.Linter {
        let name = Institute.Planner.Linter.asset(of: planner, on: platform)
        let entries = Institute.Planner.entries(Swift.String(decoding: try fetch(name), as: Swift.UTF8.self))
        guard entries.count == 1, let entry = entries.first else {
            throw .malformed(line: name, reason: "a LINTER asset is exactly one digest")
        }
        return .init(platform: platform, digest: try Institute.Planner.digest(entry))
    }
}
