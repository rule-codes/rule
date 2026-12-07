internal import Byte
import File_System
internal import JSON
internal import Rule_Model
import Rule_Source_Policy
internal import Rule_Source_Profile
import Source_Measurement
internal import Source_Profile

extension Rule.Source.Application {
    static let configurationSubject = "control:source-profile"

    static func configuration(
        policy: Rule.Source.Policy,
        preparation: Rule.Source.Preparation
    ) throws(Rule.Error) -> (
        subject: Rule.Source.Subject,
        evidence: [Rule.Source.Artifact.Evidence]
    ) {
        let directory = preparation.directory
        let declared: [(artifact: Rule.Source.Policy.Document, path: Swift.String)] =
            [
                (policy.swiftFormat, policy.swiftFormat.path),
                (policy.swiftLint, policy.swiftLint.path),
            ]
            + policy.bundles.map { bundle in
                let artifact = policy.linter(
                    bundle: bundle,
                    rules: bundle.rules
                )
                return (
                    artifact,
                    "\(bundle.token)-\(artifact.path)"
                )
            }
        var artifacts: [Rule.Source.Artifact] = []
        var evidence: [Rule.Source.Artifact.Evidence] = []
        for entry in declared {
            let declaration = entry.artifact
            let path = entry.path
            let component: File.Path.Component
            do throws(File.Path.Component.Error) { component = try .init(path) } catch {
                throw .configuration("invalid source configuration artifact path \(path): \(error)")
            }
            let file = directory[file: component]
            let actual: Rule.Source.Profile.Digest
            let readReason: Rule.Source.Reason?
            do throws(Rule.Error) {
                actual = try Self.digest(file: file.path.description)
                readReason = nil
            } catch {
                actual = .init("unreadable")
                readReason = .init(code: "configuration-read", detail: "\(error)")
            }
            let artifact = Rule.Source.Artifact(
                path: path,
                kind: .configuration,
                purpose: .generatedPolicy,
                provenance: .generated(
                    .init(
                        owner: .init(Self.configurationSubject),
                        input: "Rule.Source.Policy",
                        revision: policy.revision,
                        digest: .init(declaration.digest.hex)
                    )
                ),
                digest: .init(actual.hex)
            )
            let schema = Self.schema(file: file, expected: declaration.schema)
            let expected = Rule.Source.Artifact.Identity(
                digest: .init(declaration.digest.hex),
                schema: .init(declaration.schema)
            )
            let measured = Rule.Source.Artifact.Identity(
                digest: .init(actual.hex),
                schema: .init(schema.token)
            )
            let verdict: Rule.Source.Artifact.Verdict =
                if let reason = readReason ?? schema.reason {
                    .unmeasured([reason])
                } else if measured == expected {
                    .clean
                } else {
                    .findings([
                        .init(code: "configuration-identity", detail: path)
                    ])
                }
            artifacts.append(artifact)
            evidence.append(
                .init(
                    subject: Self.configurationSubject,
                    artifact: artifact,
                    predicate: policy.configuration.predicate,
                    actual: measured,
                    expected: expected,
                    verdict: verdict
                )
            )
        }
        return (
            subject: .init(
                identity: Self.configurationSubject,
                root: preparation.directory.path.string,
                artifacts: artifacts
            ),
            evidence: evidence
        )
    }

    private static func schema(
        file: File,
        expected: Swift.String
    ) -> (token: Swift.String, reason: Rule.Source.Reason?) {
        let contents: Swift.String
        do throws(Either<File.System.Read.Full.Error, Never>) {
            contents = try file.read.full { bytes in
                var storage: [Byte] = []
                storage.reserveCapacity(bytes.count)
                for index in bytes.indices { storage.append(bytes[index]) }
                return Swift.String(decoding: storage, as: Swift.UTF8.self)
            }
        } catch {
            return ("unreadable", .init(code: "configuration-read", detail: file.description))
        }
        if expected.hasPrefix("swiftlint:") {
            return (expected, nil)
        }
        let document: JSON
        do throws(JSON.Error) { document = try JSON.parse(contents) } catch {
            return ("malformed", .init(code: "configuration-schema", detail: "\(error)"))
        }
        guard let object = document.dictionary else {
            return ("malformed", .init(code: "configuration-schema", detail: file.description))
        }
        let prefix: Swift.String
        let key: Swift.String
        if expected.hasPrefix("swift-format:") {
            prefix = "swift-format:"
            key = "version"
        } else {
            prefix = "swift-linter-profile:"
            key = "schema"
        }
        guard let value = object[key] else {
            return ("malformed", .init(code: "configuration-schema", detail: file.description))
        }
        let version: Swift.Int
        do throws(JSON.Error) { version = try Swift.Int(json: value) } catch {
            return ("malformed", .init(code: "configuration-schema", detail: "\(error)"))
        }
        return (prefix + version.description, nil)
    }
}
