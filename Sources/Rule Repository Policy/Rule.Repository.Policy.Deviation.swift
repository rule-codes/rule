import Byte
import File_System
public import Rule_Model

extension Rule.Repository.Policy {
    public struct Deviation: Swift.Sendable, Swift.Equatable {
        public let platforms: Swift.String
        public let embeddedTarget: Swift.String
        /// `timeout-minutes:` as written; empty when absent. Validated by
        /// `Rule.CI.Timeout` when the plan reads it.
        public let timeout: Swift.String
        /// `layer:` as written; empty when absent. A repository in rule-codes states its layer here; one in another
        /// Rule organization may, and the stated layer comes before its organization's.
        public let layer: Swift.String
        /// `class:` as written; empty when absent. A product states `class: product`.
        public let kind: Swift.String
        /// `visibility:` as written; empty when absent. A repository that is not public states `visibility: private`,
        /// and the licence rules read nothing there (rule-codes/rule#47).
        public let visibility: Swift.String
        /// `ci:` as written; empty when absent. A repository of reproducers that its own workflow runs one by one
        /// states `ci: per-issue`: it is not one package, and the sweep does not lint its source.
        public let ci: Swift.String

        public init(
            platforms: Swift.String = "",
            embeddedTarget: Swift.String = "",
            timeout: Swift.String = "",
            layer: Swift.String = "",
            kind: Swift.String = "",
            visibility: Swift.String = "",
            ci: Swift.String = ""
        ) {
            self.platforms = platforms
            self.embeddedTarget = embeddedTarget
            self.timeout = timeout
            self.layer = layer
            self.kind = kind
            self.visibility = visibility
            self.ci = ci
        }
    }
}

extension Rule.Repository.Policy.Deviation {
    public static let path = ".github/metadata.yaml"

    public init(metadata text: Swift.String) {
        var values: [Swift.String: Swift.String] = [:]
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            guard let first = line.first, first != " ", first != "#",
                let colon = line.firstIndex(of: ":")
            else { continue }
            let key = Swift.String(line[..<colon])
            var value = line[line.index(after: colon)...].trimmingPrefix(" ")
            if let hash = value.indices.first(where: { value[$0] == "#" && $0 > value.startIndex && value[value.index(before: $0)] == " " }) {
                value = value[..<hash]
            }
            while value.last == " " { value = value.dropLast() }
            if value.count >= 2, let quote = value.first, quote == "\"" || quote == "'", value.last == quote {
                value = value.dropFirst().dropLast()
            }
            values[key] = Swift.String(value)
        }
        self.init(
            platforms: values["platforms"] ?? "",
            embeddedTarget: values["embedded-target"] ?? "",
            timeout: values["timeout-minutes"] ?? "",
            layer: values["layer"] ?? "",
            kind: values["class"] ?? "",
            visibility: values["visibility"] ?? "",
            ci: values["ci"] ?? ""
        )
    }
}

extension Rule.Repository.Policy.Deviation {
    public static func read(root: Swift.String) -> Self {
        let filePath: File.Path
        do { filePath = try File.Path("\(root)/\(Self.path)" as Swift.String) } catch { return Self() }
        let bytes: [Byte]
        do throws(Either<File.System.Read.Full.Error, Never>) {
            bytes = try File(filePath).read.full { view in
                var storage = [Byte]()
                storage.reserveCapacity(view.count)
                for index in view.indices {
                    storage.append(view[index])
                }
                return storage
            }
        } catch {
            return Self()
        }
        return Self(metadata: Swift.String(decoding: bytes, as: Swift.UTF8.self))
    }
}

extension Rule.Repository.Policy.Deviation {

    /// Whether the repository is public: it does not state `visibility: private`.
    public var published: Swift.Bool { visibility != "private" }
}
