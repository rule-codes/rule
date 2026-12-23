#if Command
    internal import Byte
    internal import NIST_FIPS_180_4
    internal import Rule

    extension Rule.Sweep.Lint {
        package enum Identity {}
    }

    extension Rule.Sweep.Lint.Identity {
        package static let prefixes = ["Sources/Rule Linter", "Sources/Linter", "Sources/Rule Source", "Sources/Source ", "Package.swift"]

        package static func id(listing: Swift.String) -> Swift.String {
            "lint:" + digest(listing: listing, title: "rule lint rules 1") { path in prefixes.contains { path.hasPrefix($0) } }
        }

        static func digest(listing: Swift.String, title: Swift.String, holds: (Swift.String) -> Swift.Bool) -> Swift.String {
            let lines =
                listing.split(separator: "\n")
                .compactMap { line -> Swift.String? in
                    guard let tab = line.firstIndex(of: "\t") else { return nil }
                    let path = Swift.String(line[line.index(after: tab)...])
                    guard holds(path) else { return nil }
                    let object = line[..<tab].split(separator: " ").last.map(Swift.String.init) ?? ""
                    return "\(path)\t\(object)"
                }
                .sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
            var text = title
            for line in lines { text += "\n" + line }
            let bytes = text.utf8.map(Byte.init(_:))
            return NIST.FIPS.`180-4`.SHA256.digest(bytes).hex
        }
    }
#endif
