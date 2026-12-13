internal import Rule

extension Rule.CI.Canon.Gitignore {
    package enum Capability: String, CaseIterable, Sendable, Equatable {
        case benchmark = "benchmark baseline"
        case snapshot = "snapshot baseline"
        case environment = "environment example"
        case corpus = "repository policy corpus"
        case provenance = "fixture provenance manifest"
        case editor = "editor configuration"
    }
}

extension Rule.CI.Canon.Gitignore.Capability {

    package var admission: String {
        switch self {
        case .benchmark: "!**/.benchmarks/"
        case .snapshot: "!**/.snapshots/"
        case .environment: "!/.env.example"
        case .corpus: "!/canon/"
        case .provenance: "!**/Fixtures/MANIFEST.md"
        case .editor: "!/.editorconfig"
        }
    }

    package static var block: String {
        "# Closed semantic capability admissions\n"
            + allCases.map(\.admission).joined(separator: "\n") + "\n"
    }
}
